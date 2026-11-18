"""Professional PyTorch training & evaluation pipeline for ProductMatteNet."""

from __future__ import annotations

import argparse
import json
import time
from dataclasses import asdict, dataclass
from pathlib import Path

import torch
import torch.nn as nn
import torch.nn.functional as F
from torch.utils.data import DataLoader

from .dataset import ProductMattingDataset
from .model import DEVELOPER_PROFILE, ProductMatteNet, save_checkpoint

DEFAULT_CKPT_PATH = Path(__file__).resolve().parent / "checkpoints" / "product_matte_best.pt"
DEFAULT_METRICS_PATH = Path(__file__).resolve().parent / "checkpoints" / "metrics.json"
DEFAULT_CUSTOM_DIR = Path(__file__).resolve().parent / "data" / "custom"


def select_device(preferred: str = "auto") -> torch.device:
    if preferred != "auto":
        return torch.device(preferred)
    if torch.backends.mps.is_available():
        return torch.device("mps")
    if torch.cuda.is_available():
        return torch.device("cuda")
    return torch.device("cpu")


class MatteCompositeLoss(nn.Module):
    """Combines pixel BCE, Soft Dice, L1 Alpha, Sobel Gradient L1, and Edge BCE."""

    def __init__(self) -> None:
        super().__init__()
        sobel_x = torch.tensor(
            [[-1.0, 0.0, 1.0], [-2.0, 0.0, 2.0], [-1.0, 0.0, 1.0]],
            dtype=torch.float32,
        ).view(1, 1, 3, 3)
        sobel_y = sobel_x.transpose(2, 3).contiguous()
        self.register_buffer("sobel_x", sobel_x, persistent=False)
        self.register_buffer("sobel_y", sobel_y, persistent=False)

    def _grad(self, x: torch.Tensor) -> torch.Tensor:
        gx = F.conv2d(x, self.sobel_x, padding=1)
        gy = F.conv2d(x, self.sobel_y, padding=1)
        return torch.sqrt(gx * gx + gy * gy + 1e-6)

    @staticmethod
    def _boundary_band(mask: torch.Tensor, radius: int = 2) -> torch.Tensor:
        k = 2 * radius + 1
        dil = F.max_pool2d(mask, kernel_size=k, stride=1, padding=radius)
        ero = -F.max_pool2d(-mask, kernel_size=k, stride=1, padding=radius)
        return (dil - ero).clamp(0.0, 1.0)

    def forward(
        self,
        outputs: dict[str, torch.Tensor],
        target_alpha: torch.Tensor,
    ) -> tuple[torch.Tensor, dict[str, float]]:
        alpha_logits = outputs["alpha_logits"]
        alpha_prob = outputs["alpha"]
        edge_logits = outputs["edge_logits"]

        bce = F.binary_cross_entropy_with_logits(alpha_logits, target_alpha)
        l1 = F.l1_loss(alpha_prob, target_alpha)

        inter = (alpha_prob * target_alpha).sum(dim=(1, 2, 3))
        union = (alpha_prob + target_alpha).sum(dim=(1, 2, 3))
        dice = (1.0 - (2.0 * inter + 1e-5) / (union + 1e-5)).mean()

        grad_l1 = F.l1_loss(self._grad(alpha_prob), self._grad(target_alpha))

        target_bin = (target_alpha >= 0.5).float()
        target_edge = self._boundary_band(target_bin, radius=2)
        edge_bce = F.binary_cross_entropy_with_logits(edge_logits, target_edge)

        total = 1.0 * bce + 1.0 * dice + 0.75 * l1 + 0.5 * grad_l1 + 0.4 * edge_bce
        parts = {
            "total": float(total.item()),
            "bce": float(bce.item()),
            "dice": float(dice.item()),
            "l1": float(l1.item()),
            "grad": float(grad_l1.item()),
            "edge": float(edge_bce.item()),
        }
        return total, parts


@dataclass
class EvalMetrics:
    iou: float
    f1: float
    mae: float
    boundary_iou: float
    val_loss: float


@torch.no_grad()
def evaluate(
    model: ProductMatteNet,
    loader: DataLoader,
    criterion: MatteCompositeLoss,
    device: torch.device,
) -> EvalMetrics:
    model.eval()
    total_loss = 0.0
    total_mae = 0.0
    inter_sum = 0.0
    union_sum = 0.0
    pred_pos_sum = 0.0
    gt_pos_sum = 0.0
    b_inter_sum = 0.0
    b_union_sum = 0.0
    batches = 0

    for imgs, masks in loader:
        imgs = imgs.to(device)
        masks = masks.to(device)
        out = model(imgs)
        loss, _ = criterion(out, masks)
        prob = out["alpha"]

        total_loss += float(loss.item())
        total_mae += float(F.l1_loss(prob, masks).item())

        pred_bin = prob >= 0.5
        gt_bin = masks >= 0.5
        inter_sum += float((pred_bin & gt_bin).sum().item())
        union_sum += float((pred_bin | gt_bin).sum().item())
        pred_pos_sum += float(pred_bin.sum().item())
        gt_pos_sum += float(gt_bin.sum().item())

        # Boundary IoU within 5px contour trimap
        gt_f = gt_bin.float()
        dil = F.max_pool2d(gt_f, kernel_size=5, stride=1, padding=2)
        ero = -F.max_pool2d(-gt_f, kernel_size=5, stride=1, padding=2)
        band = (dil - ero) > 0.5
        b_inter_sum += float((pred_bin & gt_bin & band).sum().item())
        b_union_sum += float(((pred_bin | gt_bin) & band).sum().item())
        batches += 1

    iou = inter_sum / max(1.0, union_sum)
    f1 = (2.0 * inter_sum) / max(1.0, pred_pos_sum + gt_pos_sum)
    b_iou = b_inter_sum / max(1.0, b_union_sum)
    return EvalMetrics(
        iou=round(iou, 4),
        f1=round(f1, 4),
        mae=round(total_mae / max(1, batches), 4),
        boundary_iou=round(b_iou, 4),
        val_loss=round(total_loss / max(1, batches), 4),
    )


def train_model(
    *,
    epochs: int = 8,
    train_samples: int = 384,
    val_samples: int = 64,
    batch_size: int = 8,
    img_size: int = 256,
    lr: float = 3e-4,
    seed: int = 42,
    device_name: str = "auto",
    pretrained: bool = True,
    custom_dir: Path = DEFAULT_CUSTOM_DIR,
    ckpt_path: Path = DEFAULT_CKPT_PATH,
    metrics_path: Path = DEFAULT_METRICS_PATH,
) -> dict:
    torch.manual_seed(seed)
    device = select_device(device_name)

    train_ds = ProductMattingDataset(
        num_samples=train_samples,
        img_size=img_size,
        custom_dir=custom_dir,
        seed=seed,
        is_train=True,
    )
    val_ds = ProductMattingDataset(
        num_samples=val_samples,
        img_size=img_size,
        custom_dir=custom_dir,
        seed=seed + 99991,
        is_train=False,
    )
    train_loader = DataLoader(train_ds, batch_size=batch_size, shuffle=True, num_workers=0)
    val_loader = DataLoader(val_ds, batch_size=batch_size, shuffle=False, num_workers=0)

    model = ProductMatteNet(pretrained_backbone=pretrained).to(device)
    criterion = MatteCompositeLoss().to(device)

    optimizer = torch.optim.AdamW(
        [
            {"params": list(model.encoder_parameters()), "lr": lr * 0.25},
            {"params": list(model.decoder_parameters()), "lr": lr},
        ],
        weight_decay=1e-4,
    )
    scheduler = torch.optim.lr_scheduler.CosineAnnealingLR(
        optimizer, T_max=max(1, epochs), eta_min=lr * 0.05
    )

    history: list[dict] = []
    best_iou = -1.0
    best_metrics: EvalMetrics | None = None
    t0 = time.perf_counter()

    print(
        f"[AI Studio Train] device={device.type} | epochs={epochs} | "
        f"train={train_samples} | val={val_samples} | img_size={img_size} | "
        f"custom_pairs={len(train_ds.custom_pairs)}"
    )

    for epoch in range(1, epochs + 1):
        ep_start = time.perf_counter()
        train_ds.seed = seed + epoch * 997
        model.train()
        running_loss = 0.0
        steps = 0

        for imgs, masks in train_loader:
            imgs = imgs.to(device)
            masks = masks.to(device)
            optimizer.zero_grad(set_to_none=True)
            out = model(imgs)
            loss, _ = criterion(out, masks)
            loss.backward()
            torch.nn.utils.clip_grad_norm_(model.parameters(), max_norm=2.0)
            optimizer.step()

            running_loss += float(loss.item())
            steps += 1

        scheduler.step()
        train_loss = round(running_loss / max(1, steps), 4)
        val_m = evaluate(model, val_loader, criterion, device)
        ep_sec = round(time.perf_counter() - ep_start, 2)

        row = {
            "epoch": epoch,
            "train_loss": train_loss,
            **asdict(val_m),
            "seconds": ep_sec,
        }
        history.append(row)
        print(
            f"  Epoch {epoch:02d}/{epochs:02d} ({ep_sec:.1f}s) | "
            f"train_loss={train_loss:.4f} | val_loss={val_m.val_loss:.4f} | "
            f"IoU={val_m.iou:.4f} | F1={val_m.f1:.4f} | "
            f"BoundaryIoU={val_m.boundary_iou:.4f} | MAE={val_m.mae:.4f}"
        )

        if val_m.iou >= best_iou:
            best_iou = val_m.iou
            best_metrics = val_m
            save_checkpoint(
                ckpt_path,
                model,
                epoch=epoch,
                img_size=img_size,
                metrics=asdict(val_m),
            )

    total_sec = round(time.perf_counter() - t0, 2)
    summary = {
        "arch": "ProductMatteNet-MobileNetV3-ASPP",
        "developer_profile": DEVELOPER_PROFILE,
        "device": device.type,
        "epochs": epochs,
        "img_size": img_size,
        "train_samples": train_samples,
        "val_samples": val_samples,
        "custom_pairs": len(train_ds.custom_pairs),
        "total_seconds": total_sec,
        "best_metrics": asdict(best_metrics) if best_metrics else {},
        "history": history,
        "checkpoint": str(ckpt_path),
    }
    metrics_path.parent.mkdir(parents=True, exist_ok=True)
    metrics_path.write_text(json.dumps(summary, indent=2))
    print(f"[AI Studio Train] Done in {total_sec:.1f}s | Best IoU={best_iou:.4f} -> {ckpt_path}")
    return summary


def main() -> None:
    parser = argparse.ArgumentParser(description="Train ProductMatteNet for KBI Stock photos")
    parser.add_argument("--epochs", type=int, default=8)
    parser.add_argument("--train-samples", type=int, default=384)
    parser.add_argument("--val-samples", type=int, default=64)
    parser.add_argument("--batch-size", type=int, default=8)
    parser.add_argument("--img-size", type=int, default=256)
    parser.add_argument("--lr", type=float, default=3e-4)
    parser.add_argument("--seed", type=int, default=42)
    parser.add_argument("--device", type=str, default="auto")
    parser.add_argument("--no-pretrained", action="store_true")
    parser.add_argument("--ckpt", type=Path, default=DEFAULT_CKPT_PATH)
    parser.add_argument("--metrics", type=Path, default=DEFAULT_METRICS_PATH)
    args = parser.parse_args()

    train_model(
        epochs=args.epochs,
        train_samples=args.train_samples,
        val_samples=args.val_samples,
        batch_size=args.batch_size,
        img_size=args.img_size,
        lr=args.lr,
        seed=args.seed,
        device_name=args.device,
        pretrained=not args.no_pretrained,
        ckpt_path=args.ckpt,
        metrics_path=args.metrics,
    )


if __name__ == "__main__":
    main()
