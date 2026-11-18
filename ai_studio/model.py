"""PyTorch ProductMatteNet architecture for retail product studio cutouts."""

from __future__ import annotations

from pathlib import Path
from typing import Any

import torch
import torch.nn as nn
import torch.nn.functional as F
from torchvision.models import MobileNet_V3_Large_Weights, mobilenet_v3_large


class SqueezeExcite(nn.Module):
    """Channel attention gate for decoder skip refinement."""

    def __init__(self, channels: int, reduction: int = 4) -> None:
        super().__init__()
        mid = max(8, channels // reduction)
        self.fc1 = nn.Conv2d(channels, mid, 1)
        self.fc2 = nn.Conv2d(mid, channels, 1)

    def forward(self, x: torch.Tensor) -> torch.Tensor:
        w = F.adaptive_avg_pool2d(x, 1)
        w = F.silu(self.fc1(w))
        w = torch.sigmoid(self.fc2(w))
        return x * w


class ConvBNAct(nn.Module):
    """Depthwise-friendly Conv-GroupNorm/BN-SiLU block."""

    def __init__(
        self,
        in_ch: int,
        out_ch: int,
        kernel_size: int = 3,
        dilation: int = 1,
    ) -> None:
        super().__init__()
        pad = ((kernel_size - 1) * dilation) // 2
        self.block = nn.Sequential(
            nn.Conv2d(
                in_ch,
                out_ch,
                kernel_size,
                padding=pad,
                dilation=dilation,
                bias=False,
            ),
            nn.BatchNorm2d(out_ch),
            nn.SiLU(inplace=True),
        )

    def forward(self, x: torch.Tensor) -> torch.Tensor:
        return self.block(x)


class ASPPBridge(nn.Module):
    """Multi-scale context bridge capturing both small caps and full bottles."""

    def __init__(self, in_ch: int, out_ch: int = 256) -> None:
        super().__init__()
        self.b0 = ConvBNAct(in_ch, out_ch, kernel_size=1)
        self.b1 = ConvBNAct(in_ch, out_ch, kernel_size=3, dilation=2)
        self.b2 = ConvBNAct(in_ch, out_ch, kernel_size=3, dilation=4)
        self.pool = nn.Sequential(
            nn.AdaptiveAvgPool2d(1),
            nn.Conv2d(in_ch, out_ch, 1, bias=False),
            nn.SiLU(inplace=True),
        )
        self.proj = nn.Sequential(
            ConvBNAct(out_ch * 4, out_ch, kernel_size=1),
            nn.Dropout2d(0.1),
        )

    def forward(self, x: torch.Tensor) -> torch.Tensor:
        h, w = x.shape[-2:]
        p = F.interpolate(self.pool(x), size=(h, w), mode="bilinear", align_corners=False)
        feats = torch.cat([self.b0(x), self.b1(x), self.b2(x), p], dim=1)
        return self.proj(feats)


class DecoderBlock(nn.Module):
    """Attention-gated U-Net upsampling stage."""

    def __init__(self, in_ch: int, skip_ch: int, out_ch: int) -> None:
        super().__init__()
        self.reduce_skip = nn.Conv2d(skip_ch, out_ch // 2, 1, bias=False)
        self.se = SqueezeExcite(in_ch + out_ch // 2)
        self.conv1 = ConvBNAct(in_ch + out_ch // 2, out_ch, kernel_size=3)
        self.conv2 = ConvBNAct(out_ch, out_ch, kernel_size=3)

    def forward(self, x: torch.Tensor, skip: torch.Tensor) -> torch.Tensor:
        x = F.interpolate(x, size=skip.shape[-2:], mode="bilinear", align_corners=False)
        s = self.reduce_skip(skip)
        merged = self.se(torch.cat([x, s], dim=1))
        return self.conv2(self.conv1(merged))


class RGBRefiner(nn.Module):
    """Full-resolution residual refinement guided by RGB + Sobel gradient magnitude."""

    def __init__(self, feat_ch: int) -> None:
        super().__init__()
        # feat_ch + 3 (RGB) + 1 (Sobel gradient)
        in_ch = feat_ch + 4
        self.net = nn.Sequential(
            ConvBNAct(in_ch, 48, kernel_size=3),
            ConvBNAct(48, 32, kernel_size=3),
            ConvBNAct(32, 24, kernel_size=3),
        )
        self.alpha_head = nn.Conv2d(24, 1, kernel_size=1)
        self.edge_head = nn.Conv2d(24, 1, kernel_size=1)

        sobel_x = torch.tensor(
            [[-1.0, 0.0, 1.0], [-2.0, 0.0, 2.0], [-1.0, 0.0, 1.0]],
            dtype=torch.float32,
        ).view(1, 1, 3, 3)
        sobel_y = sobel_x.transpose(2, 3).contiguous()
        self.register_buffer("sobel_x", sobel_x, persistent=False)
        self.register_buffer("sobel_y", sobel_y, persistent=False)

    def forward(
        self,
        coarse_feat: torch.Tensor,
        rgb: torch.Tensor,
    ) -> tuple[torch.Tensor, torch.Tensor]:
        up = F.interpolate(
            coarse_feat, size=rgb.shape[-2:], mode="bilinear", align_corners=False
        )
        lum = (
            0.299 * rgb[:, 0:1] + 0.587 * rgb[:, 1:2] + 0.114 * rgb[:, 2:3]
        )
        gx = F.conv2d(lum, self.sobel_x, padding=1)
        gy = F.conv2d(lum, self.sobel_y, padding=1)
        grad = torch.sqrt(gx * gx + gy * gy + 1e-6)
        feats = self.net(torch.cat([up, rgb, grad], dim=1))
        return self.alpha_head(feats), self.edge_head(feats)


class ProductMatteNet(nn.Module):
    """Multi-scale MobileNetV3 + ASPP + RGB-guided alpha matting network."""

    # Standard ImageNet statistics expected by pretrained MobileNetV3.
    IMAGENET_MEAN = (0.485, 0.456, 0.406)
    IMAGENET_STD = (0.229, 0.224, 0.225)

    def __init__(self, pretrained_backbone: bool = True) -> None:
        super().__init__()
        weights = MobileNet_V3_Large_Weights.DEFAULT if pretrained_backbone else None
        try:
            backbone = mobilenet_v3_large(weights=weights)
        except Exception:
            backbone = mobilenet_v3_large(weights=None)

        # Split MobileNetV3-Large `features` (17 Sequential modules) by stride:
        # /2 -> [:2] (16ch), /4 -> [2:4] (24ch), /8 -> [4:7] (40ch),
        # /16 -> [7:13] (112ch), /32 -> [13:] (960ch)
        feats = backbone.features
        self.enc1 = feats[:2]
        self.enc2 = feats[2:4]
        self.enc3 = feats[4:7]
        self.enc4 = feats[7:13]
        self.enc5 = feats[13:]

        self.aspp = ASPPBridge(960, 224)
        self.dec4 = DecoderBlock(224, 112, 128)
        self.dec3 = DecoderBlock(128, 40, 80)
        self.dec2 = DecoderBlock(80, 24, 56)
        self.dec1 = DecoderBlock(56, 16, 40)
        self.refiner = RGBRefiner(40)

        mean = torch.tensor(self.IMAGENET_MEAN, dtype=torch.float32).view(1, 3, 1, 1)
        std = torch.tensor(self.IMAGENET_STD, dtype=torch.float32).view(1, 3, 1, 1)
        self.register_buffer("mean", mean, persistent=False)
        self.register_buffer("std", std, persistent=False)

    def encoder_parameters(self):
        for m in (self.enc1, self.enc2, self.enc3, self.enc4, self.enc5):
            yield from m.parameters()

    def decoder_parameters(self):
        for m in (self.aspp, self.dec4, self.dec3, self.dec2, self.dec1, self.refiner):
            yield from m.parameters()

    def forward(self, rgb_01: torch.Tensor) -> dict[str, torch.Tensor]:
        """Accepts float RGB tensor in [0, 1] of shape (B, 3, H, W)."""
        x_norm = (rgb_01 - self.mean) / self.std
        c1 = self.enc1(x_norm)  # /2
        c2 = self.enc2(c1)      # /4
        c3 = self.enc3(c2)      # /8
        c4 = self.enc4(c3)      # /16
        c5 = self.enc5(c4)      # /32

        b = self.aspp(c5)
        d4 = self.dec4(b, c4)
        d3 = self.dec3(d4, c3)
        d2 = self.dec2(d3, c2)
        d1 = self.dec1(d2, c1)

        alpha_logits, edge_logits = self.refiner(d1, rgb_01)
        return {
            "alpha_logits": alpha_logits,
            "alpha": torch.sigmoid(alpha_logits),
            "edge_logits": edge_logits,
            "edge": torch.sigmoid(edge_logits),
        }


DEVELOPER_PROFILE = {
    "developer": "Choeurn Tekchas",
    "nickname": "JJ",
    "display_name": "Choeurn Tekchas (JJ)",
    "role": "Software Engineer",
    "title": "Software Engineer & Creator of Kampuchea Business Intelligence",
    "app": "Kampuchea Business Intelligence (KBI Super-App)",
    "bio": (
        "Choeurn Tekchas (JJ) is the developer and software engineer behind Kampuchea Business Intelligence. "
        "He engineered the full super-app architecture: Flutter client, MySQL and Supabase backends, "
        "and custom PyTorch AI models (ProductMatteNet) for smart retail and business intelligence."
    ),
}


def save_checkpoint(
    path: Path | str,
    model: ProductMatteNet,
    *,
    epoch: int,
    img_size: int,
    metrics: dict[str, Any],
    developer_profile: dict[str, Any] | None = None,
) -> None:
    target = Path(path)
    target.parent.mkdir(parents=True, exist_ok=True)
    torch.save(
        {
            "state_dict": model.state_dict(),
            "epoch": epoch,
            "img_size": img_size,
            "metrics": metrics,
            "arch": "ProductMatteNet-MobileNetV3-ASPP",
            "developer_profile": developer_profile or DEVELOPER_PROFILE,
        },
        target,
    )


def load_checkpoint(
    path: Path | str,
    device: torch.device,
) -> tuple[ProductMatteNet, dict[str, Any]]:
    payload = torch.load(Path(path), map_location="cpu", weights_only=False)
    model = ProductMatteNet(pretrained_backbone=False)
    model.load_state_dict(payload["state_dict"], strict=True)
    model.to(device)
    model.eval()
    return model, {
        "epoch": payload.get("epoch", 0),
        "img_size": payload.get("img_size", 320),
        "metrics": payload.get("metrics", {}),
        "arch": payload.get("arch", "ProductMatteNet-MobileNetV3-ASPP"),
        "developer_profile": payload.get("developer_profile", DEVELOPER_PROFILE),
    }
