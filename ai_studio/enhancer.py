"""Production product cutout inference, matting refinement, and studio compositing."""

from __future__ import annotations

import io
import time
from dataclasses import dataclass
from pathlib import Path

import numpy as np
from PIL import Image, ImageEnhance, ImageFilter
from scipy import ndimage
import torch
import torch.nn.functional as F

from .model import DEVELOPER_PROFILE, ProductMatteNet, load_checkpoint

DEFAULT_CKPT_PATH = Path(__file__).resolve().parent / "checkpoints" / "product_matte_best.pt"


@dataclass
class CleanProductResult:
    png_bytes: bytes
    width: int
    height: int
    foreground_ratio: float
    inference_ms: float
    model_version: str
    device: str
    bbox: tuple[int, int, int, int]


def _box_filter(arr: np.ndarray, radius: int) -> np.ndarray:
    """Fast O(N) 2D mean filter via uniform_filter."""
    size = 2 * radius + 1
    return ndimage.uniform_filter(arr, size=size, mode="nearest")


def guided_alpha_filter(guide_gray: np.ndarray, src_alpha: np.ndarray, radius: int = 4, eps: float = 1e-4) -> np.ndarray:
    """He et al. Fast Guided Filter snapping predicted soft matte to RGB edges."""
    I = guide_gray.astype(np.float32)
    p = src_alpha.astype(np.float32)

    mean_I = _box_filter(I, radius)
    mean_p = _box_filter(p, radius)
    corr_I = _box_filter(I * I, radius)
    corr_Ip = _box_filter(I * p, radius)

    var_I = np.maximum(0.0, corr_I - mean_I * mean_I)
    cov_Ip = corr_Ip - mean_I * mean_p

    a = cov_Ip / (var_I + eps)
    b = mean_p - a * mean_I

    mean_a = _box_filter(a, radius)
    mean_b = _box_filter(b, radius)

    q = mean_a * I + mean_b
    return np.clip(q, 0.0, 1.0)


def _refine_mask_components(alpha: np.ndarray) -> np.ndarray:
    """Keeps significant foreground objects, fills tiny specular pinholes, preserves real holes."""
    h, w = alpha.shape
    binary = alpha >= 0.48
    if not np.any(binary):
        return alpha

    labeled, num = ndimage.label(binary)
    if num > 1:
        sizes = np.bincount(labeled.ravel())
        sizes[0] = 0
        max_size = sizes.max()
        # Keep components at least 8% of largest component (handles multi-pack/paired items)
        keep_ids = np.where(sizes >= max(16, max_size * 0.08))[0]
        keep_mask = np.isin(labeled, keep_ids)
    else:
        keep_mask = binary

    # Fill ONLY tiny specular glare holes (< 0.8% of image) so handle holes stay open!
    filled = ndimage.binary_fill_holes(keep_mask)
    holes = filled & ~keep_mask
    if np.any(holes):
        hole_lbl, h_num = ndimage.label(holes)
        hole_sizes = np.bincount(hole_lbl.ravel())
        max_pinhole = max(12, int(h * w * 0.008))
        for hid in range(1, h_num + 1):
            if hole_sizes[hid] <= max_pinhole:
                keep_mask[hole_lbl == hid] = True

    # Restrict soft alpha tightly to dilated kept components to eliminate background noise.
    support = ndimage.binary_dilation(keep_mask, iterations=4)
    cleaned = np.where(support, alpha, 0.0)
    # Boost confident interior, preserve soft transitions only near edges.
    cleaned = np.where(keep_mask & (cleaned > 0.72), np.maximum(cleaned, np.clip((cleaned - 0.72) / 0.28 * 0.2 + 0.8, 0.8, 1.0)), cleaned)
    return np.clip(cleaned, 0.0, 1.0)


def _decontaminate_spill(rgb_f: np.ndarray, alpha: np.ndarray) -> np.ndarray:
    """Removes background color bleeding on semi-transparent boundary fringe pixels."""
    h, w, _ = rgb_f.shape
    border_mask = alpha < 0.08
    if np.count_nonzero(border_mask) > 16:
        bg_est = np.median(rgb_f[border_mask], axis=0)
    else:
        edge_pixels = np.concatenate(
            [rgb_f[0], rgb_f[-1], rgb_f[:, 0], rgb_f[:, -1]], axis=0
        )
        bg_est = np.median(edge_pixels, axis=0)

    fringe = (alpha > 0.03) & (alpha < 0.90)
    out = rgb_f.copy()
    if np.any(fringe):
        a = alpha[fringe][:, None]
        recovered = (rgb_f[fringe] - (1.0 - a) * bg_est[None, :]) / np.maximum(a, 0.22)
        blend = np.clip((0.90 - alpha[fringe]) / 0.87, 0.0, 0.75)[:, None]
        out[fringe] = rgb_f[fringe] * (1.0 - blend) + np.clip(recovered, 0.0, 1.0) * blend
    return out


class ProductStudioEnhancer:
    """Runs trained ProductMatteNet + studio lighting & pure #FFFFFF compositing."""

    def __init__(
        self,
        checkpoint_path: Path | str | None = DEFAULT_CKPT_PATH,
        *,
        device: str = "auto",
        infer_size: int | None = None,
    ) -> None:
        if device == "auto":
            if torch.backends.mps.is_available():
                self.device = torch.device("mps")
            elif torch.cuda.is_available():
                self.device = torch.device("cuda")
            else:
                self.device = torch.device("cpu")
        else:
            self.device = torch.device(device)

        ckpt = Path(checkpoint_path) if checkpoint_path else None
        if ckpt is not None and ckpt.is_file():
            self.model, meta = load_checkpoint(ckpt, self.device)
            self.model_version = f"{meta['arch']}@ep{meta['epoch']}"
            self.infer_size = infer_size or int(meta.get("img_size", 256))
            self.metrics = meta.get("metrics", {})
            self.developer_profile = meta.get("developer_profile", DEVELOPER_PROFILE)
            self.model_loaded = True
        else:
            self.model = ProductMatteNet(pretrained_backbone=True).to(self.device).eval()
            self.model_version = "ProductMatteNet-untrained"
            self.infer_size = infer_size or 256
            self.metrics = {}
            self.developer_profile = DEVELOPER_PROFILE
            self.model_loaded = False

    @torch.no_grad()
    def predict_alpha(self, rgb_image: Image.Image, *, tta: bool = True) -> np.ndarray:
        """Predicts continuous full-resolution alpha matte [0, 1] for an RGB PIL image."""
        orig_w, orig_h = rgb_image.size
        resized = rgb_image.resize(
            (self.infer_size, self.infer_size), Image.Resampling.BILINEAR
        )
        arr = np.asarray(resized, dtype=np.float32) / 255.0
        tensor = torch.from_numpy(arr).permute(2, 0, 1).unsqueeze(0).to(self.device)

        alpha_t = self.model(tensor)["alpha"]
        if tta:
            flipped = torch.flip(tensor, dims=[3])
            alpha_flip = torch.flip(self.model(flipped)["alpha"], dims=[3])
            alpha_t = 0.5 * (alpha_t + alpha_flip)

        alpha_up = F.interpolate(
            alpha_t, size=(orig_h, orig_w), mode="bilinear", align_corners=False
        )
        alpha_np = alpha_up[0, 0].detach().cpu().numpy()

        # Edge-guided matting refinement guided by full-resolution luminance
        rgb_np = np.asarray(rgb_image, dtype=np.float32) / 255.0
        lum = 0.299 * rgb_np[:, :, 0] + 0.587 * rgb_np[:, :, 1] + 0.114 * rgb_np[:, :, 2]
        cleaned = _refine_mask_components(alpha_np)
        guided = guided_alpha_filter(lum, cleaned, radius=4, eps=2e-4)

        # Preserve sharp boundary affinity where guided filter stayed close to neural mask
        boundary = (cleaned > 0.03) & (cleaned < 0.96)
        blended = np.where(boundary, 0.45 * cleaned + 0.55 * guided, cleaned)
        return np.clip(blended, 0.0, 1.0)

    def clean_image(
        self,
        image_bytes: bytes,
        *,
        canvas_size: int = 1024,
        tta: bool = True,
        add_contact_shadow: bool = True,
    ) -> CleanProductResult:
        """Processes raw photo bytes into a centered studio white-background PNG."""
        t0 = time.perf_counter()
        src = Image.open(io.BytesIO(image_bytes)).convert("RGBA")

        # Limit ultra-high camera images before processing for snappy mobile UX.
        max_dim = 1280
        if max(src.size) > max_dim:
            scale = max_dim / max(src.size)
            src = src.resize(
                (max(1, round(src.width * scale)), max(1, round(src.height * scale))),
                Image.Resampling.LANCZOS,
            )

        orig_alpha = np.asarray(src.getchannel("A"), dtype=np.float32) / 255.0
        rgb_img = Image.alpha_composite(
            Image.new("RGBA", src.size, (255, 255, 255, 255)), src
        ).convert("RGB")

        pred_alpha = self.predict_alpha(rgb_img, tta=tta)
        # Respect pre-existing transparency if input was already a transparent PNG.
        alpha = pred_alpha * orig_alpha

        fg_ratio = float((alpha >= 0.45).mean())
        # Safety guard if image is blank or model saw no distinct foreground
        if fg_ratio < 0.015 or fg_ratio > 0.98:
            alpha = orig_alpha
            fg_ratio = float((alpha >= 0.45).mean())

        rgb_f = np.asarray(rgb_img, dtype=np.float32) / 255.0
        rgb_f = _decontaminate_spill(rgb_f, alpha)

        # Studio lighting polish (foreground-safe brightness + crispness).
        fg_pil = Image.fromarray(np.clip(rgb_f * 255.0, 0, 255).astype(np.uint8), "RGB")
        fg_pil = ImageEnhance.Contrast(fg_pil).enhance(1.06)
        fg_pil = ImageEnhance.Brightness(fg_pil).enhance(1.03)
        fg_pil = fg_pil.filter(ImageFilter.UnsharpMask(radius=1.1, percent=65, threshold=4))

        alpha_u8 = Image.fromarray(np.clip(alpha * 255.0, 0, 255).astype(np.uint8), "L")
        fg_rgba = fg_pil.convert("RGBA")
        fg_rgba.putalpha(alpha_u8)

        # Tight bounding box around foreground pixels
        ys, xs = np.where(alpha > 0.20)
        if len(xs) == 0 or len(ys) == 0:
            x0, y0, x1, y1 = 0, 0, fg_rgba.width, fg_rgba.height
        else:
            x0, x1 = int(xs.min()), int(xs.max()) + 1
            y0, y1 = int(ys.min()), int(ys.max()) + 1

        cropped = fg_rgba.crop((x0, y0, x1, y1))
        cw, ch = cropped.size

        target_span = canvas_size * 0.78
        fit_scale = min(target_span / max(1, cw), target_span / max(1, ch))
        dst_w = max(1, round(cw * fit_scale))
        dst_h = max(1, round(ch * fit_scale))
        resized_fg = cropped.resize((dst_w, dst_h), Image.Resampling.LANCZOS)

        ox = (canvas_size - dst_w) // 2
        oy = (canvas_size - dst_h) // 2

        studio = Image.new("RGBA", (canvas_size, canvas_size), (255, 255, 255, 255))

        # Subtle natural studio contact drop shadow directly beneath product base.
        if add_contact_shadow:
            shadow_canvas = Image.new("RGBA", (canvas_size, canvas_size), (0, 0, 0, 0))
            sw = max(24, int(dst_w * 0.86))
            sh = max(10, int(dst_h * 0.065))
            sx0 = (canvas_size - sw) // 2
            sy0 = min(canvas_size - sh - 8, oy + dst_h - sh // 3)
            from PIL import ImageDraw

            sdraw = ImageDraw.Draw(shadow_canvas)
            sdraw.ellipse([sx0, sy0, sx0 + sw, sy0 + sh], fill=(22, 26, 24, 26))
            shadow_canvas = shadow_canvas.filter(
                ImageFilter.GaussianBlur(radius=max(6, int(canvas_size * 0.016)))
            )
            studio = Image.alpha_composite(studio, shadow_canvas)

        fg_placed = Image.new("RGBA", (canvas_size, canvas_size), (0, 0, 0, 0))
        fg_placed.paste(resized_fg, (ox, oy), resized_fg)
        studio = Image.alpha_composite(studio, fg_placed).convert("RGB")

        out_buf = io.BytesIO()
        studio.save(out_buf, format="PNG", optimize=True)
        elapsed_ms = round((time.perf_counter() - t0) * 1000.0, 2)

        return CleanProductResult(
            png_bytes=out_buf.getvalue(),
            width=canvas_size,
            height=canvas_size,
            foreground_ratio=round(fg_ratio, 4),
            inference_ms=elapsed_ms,
            model_version=self.model_version,
            device=self.device.type,
            bbox=(x0, y0, x1, y1),
        )
