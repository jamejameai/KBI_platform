"""Hybrid real + procedural retail product segmentation dataset for training."""

from __future__ import annotations

import math
import random
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageEnhance, ImageFilter
import torch
from torch.utils.data import Dataset


IMAGE_EXTS = {".png", ".jpg", ".jpeg", ".webp"}


def discover_custom_pairs(custom_dir: Path) -> list[tuple[Path, Path]]:
    """Finds `(image, mask)` pairs under `custom_dir/images` & `custom_dir/masks`."""
    img_dir = custom_dir / "images"
    mask_dir = custom_dir / "masks"
    if not img_dir.is_dir() or not mask_dir.is_dir():
        return []

    masks_by_stem: dict[str, Path] = {
        p.stem: p for p in mask_dir.iterdir() if p.suffix.lower() in IMAGE_EXTS
    }
    pairs: list[tuple[Path, Path]] = []
    for img_path in sorted(img_dir.iterdir()):
        if img_path.suffix.lower() in IMAGE_EXTS and img_path.stem in masks_by_stem:
            pairs.append((img_path, masks_by_stem[img_path.stem]))
    return pairs


def _rand_color(
    rng: random.Random,
    low: int = 25,
    high: int = 240,
) -> tuple[int, int, int]:
    return (
        rng.randint(low, high),
        rng.randint(low, high),
        rng.randint(low, high),
    )


def _shade_color(
    rgb: tuple[int, int, int],
    factor: float,
) -> tuple[int, int, int]:
    return tuple(max(0, min(255, int(c * factor))) for c in rgb)  # type: ignore[return-value]


def _make_background(size: int, rng: random.Random) -> Image.Image:
    """Synthesizes messy retail tables, walls, woodgrain, bokeh shelves, and gradients."""
    style = rng.choice(["wood", "tile", "gradient", "cluttered_shelf", "fabric", "concrete"])
    arr = np.zeros((size, size, 3), dtype=np.float32)

    yy, xx = np.mgrid[0:size, 0:size].astype(np.float32) / max(1, size - 1)

    if style == "wood":
        base = np.array(_rand_color(rng, 70, 175), dtype=np.float32)
        freq = rng.uniform(8.0, 22.0)
        grain = np.sin((yy * freq + np.sin(xx * rng.uniform(2.0, 5.0)) * 0.4) * math.pi)
        plank = ((yy * rng.randint(2, 5)).astype(np.int32) % 2) * rng.uniform(-12.0, 12.0)
        arr = base + grain[:, :, None] * rng.uniform(10.0, 22.0) + plank[:, :, None]
        if rng.random() < 0.7:
            horizon = int(size * rng.uniform(0.32, 0.52))
            wall = np.array(_rand_color(rng, 140, 235), dtype=np.float32)
            arr[:horizon] = wall * (0.94 + 0.08 * (1.0 - yy[:horizon, :, None]))
    elif style == "tile":
        base = np.array(_rand_color(rng, 150, 230), dtype=np.float32)
        arr[:] = base + (xx[:, :, None] - 0.5) * 18.0
        step = rng.randint(max(24, size // 8), max(32, size // 4))
        grout = np.array(_rand_color(rng, 90, 150), dtype=np.float32)
        arr[::step, :] = grout
        arr[:, ::step] = grout
    elif style == "gradient":
        c1 = np.array(_rand_color(rng, 40, 235), dtype=np.float32)
        c2 = np.array(_rand_color(rng, 40, 235), dtype=np.float32)
        mix = (xx * rng.uniform(0.2, 1.0) + yy * rng.uniform(0.2, 1.0)) / 1.5
        mix = np.clip(mix, 0.0, 1.0)[:, :, None]
        arr = c1 * (1.0 - mix) + c2 * mix
    elif style == "cluttered_shelf":
        c1 = np.array(_rand_color(rng, 60, 200), dtype=np.float32)
        arr[:] = c1
        img = Image.fromarray(np.clip(arr, 0, 255).astype(np.uint8), "RGB")
        draw = ImageDraw.Draw(img)
        for _ in range(rng.randint(8, 18)):
            rx0 = rng.randint(-size // 6, size)
            ry0 = rng.randint(-size // 6, size)
            rw = rng.randint(size // 10, size // 3)
            rh = rng.randint(size // 10, size // 2)
            col = _rand_color(rng, 35, 240)
            if rng.random() < 0.4:
                draw.ellipse([rx0, ry0, rx0 + rw, ry0 + rh], fill=col)
            else:
                draw.rectangle([rx0, ry0, rx0 + rw, ry0 + rh], fill=col)
        img = img.filter(ImageFilter.GaussianBlur(radius=rng.uniform(1.8, 5.5)))
        arr = np.asarray(img, dtype=np.float32)
    elif style == "fabric":
        base = np.array(_rand_color(rng, 70, 215), dtype=np.float32)
        weave = (np.sin(xx * size * 0.45) * np.sin(yy * size * 0.45)) * 11.0
        arr = base + weave[:, :, None] + (yy[:, :, None] - 0.5) * 20.0
    else:
        base = np.array(_rand_color(rng, 95, 205), dtype=np.float32)
        arr = base + (xx[:, :, None] + yy[:, :, None] - 1.0) * 24.0

    # Add realistic sensor grain.
    noise = np.random.default_rng(rng.randint(0, 2**31 - 1)).normal(0.0, 4.5, arr.shape)
    arr = np.clip(arr + noise, 0, 255).astype(np.uint8)
    return Image.fromarray(arr, "RGB")


def _draw_label(
    draw: ImageDraw.ImageDraw,
    box: tuple[int, int, int, int],
    rng: random.Random,
    body_color: tuple[int, int, int],
) -> None:
    x0, y0, x1, y1 = box
    w = max(8, x1 - x0)
    h = max(8, y1 - y0)
    # High-contrast label palette, often white/cream (challenging for simple flood-fill!)
    if rng.random() < 0.45:
        label_bg = (rng.randint(235, 255), rng.randint(235, 255), rng.randint(232, 252))
    else:
        label_bg = _rand_color(rng, 40, 235)
    accent = _rand_color(rng, 25, 225)
    draw.rounded_rectangle([x0, y0, x1, y1], radius=max(2, w // 14), fill=label_bg)

    # Graphic band + brand emblem + pseudo-text stripes.
    band_h = max(3, h // 4)
    draw.rectangle([x0, y0 + h // 10, x1, y0 + h // 10 + band_h], fill=accent)
    cx, cy = (x0 + x1) // 2, y0 + int(h * 0.55)
    rad = max(3, min(w, h) // 5)
    draw.ellipse([cx - rad, cy - rad, cx + rad, cy + rad], fill=_shade_color(accent, 0.72))
    bar_col = _shade_color(body_color, 0.45) if sum(label_bg) > 420 else (245, 245, 245)
    for k in range(3):
        ly = y0 + int(h * (0.72 + k * 0.08))
        if ly < y1 - 2:
            inset = int(w * rng.uniform(0.14, 0.28))
            draw.line([x0 + inset, ly, x1 - inset, ly], fill=bar_col, width=max(1, h // 28))


def _synthesize_product(canvas_size: int, rng: random.Random) -> Image.Image:
    """Renders an RGBA product with photorealistic shading, highlights, white labels, and holes."""
    s = canvas_size * 2  # Supersample 2x for crisp anti-aliased masks.
    img = Image.new("RGBA", (s, s), (0, 0, 0, 0))
    draw = ImageDraw.Draw(img)

    archetype = rng.choice(["bottle", "can", "box", "cup", "pouch", "jar", "bag"])
    primary = _rand_color(rng, 35, 245)
    # Include occasional white/pastel packaging (hardest case for heuristic cutout!).
    if rng.random() < 0.24:
        primary = (rng.randint(228, 252), rng.randint(228, 252), rng.randint(228, 252))
    cap_col = _rand_color(rng, 25, 235)

    cx = s // 2
    if archetype == "bottle":
        bw = int(s * rng.uniform(0.32, 0.44))
        bh = int(s * rng.uniform(0.56, 0.72))
        x0, x1 = cx - bw // 2, cx + bw // 2
        y1 = int(s * 0.88)
        y0 = y1 - bh
        shoulder_y = y0 + int(bh * 0.24)
        neck_w = int(bw * rng.uniform(0.28, 0.38))
        # Neck + cap
        draw.rectangle([cx - neck_w // 2, y0 + bh // 12, cx + neck_w // 2, shoulder_y + 4], fill=primary)
        draw.rounded_rectangle(
            [cx - neck_w // 2 - 4, y0, cx + neck_w // 2 + 4, y0 + bh // 9],
            radius=max(3, neck_w // 6),
            fill=cap_col,
        )
        # Main bottle body
        draw.rounded_rectangle([x0, shoulder_y, x1, y1], radius=max(8, bw // 4), fill=primary)
        # Cylindrical highlight & rim shadow
        draw.rectangle([x0 + bw // 6, shoulder_y + 10, x0 + bw // 3, y1 - 10], fill=_shade_color(primary, 1.18))
        draw.rectangle([x1 - bw // 6, shoulder_y + 10, x1 - bw // 16, y1 - 10], fill=_shade_color(primary, 0.80))
        _draw_label(draw, (x0 + bw // 10, shoulder_y + bh // 7, x1 - bw // 10, y1 - bh // 7), rng, primary)

    elif archetype == "can":
        cw = int(s * rng.uniform(0.34, 0.46))
        ch = int(s * rng.uniform(0.52, 0.68))
        x0, x1 = cx - cw // 2, cx + cw // 2
        y1 = int(s * 0.86)
        y0 = y1 - ch
        rim = max(6, ch // 18)
        draw.rounded_rectangle([x0, y0 + rim, x1, y1], radius=max(6, cw // 8), fill=primary)
        draw.rounded_rectangle([x0 + 3, y0, x1 - 3, y0 + rim * 2], radius=rim, fill=(210, 214, 218))
        draw.ellipse([x0 + 6, y0 + 2, x1 - 6, y0 + rim + 4], fill=(185, 190, 196))
        draw.rectangle([x0 + cw // 5, y0 + rim * 2, x0 + cw // 3, y1 - rim], fill=_shade_color(primary, 1.22))
        _draw_label(draw, (x0 + 4, y0 + ch // 4, x1 - 4, y1 - ch // 6), rng, primary)

    elif archetype == "box":
        bw = int(s * rng.uniform(0.42, 0.58))
        bh = int(s * rng.uniform(0.48, 0.68))
        depth = int(bw * rng.uniform(0.14, 0.24))
        x0 = cx - bw // 2
        x1 = x0 + bw - depth
        y1 = int(s * 0.86)
        y0 = y1 - bh
        # Front face
        draw.rectangle([x0, y0 + depth // 2, x1, y1], fill=primary)
        # Side face (3D perspective)
        draw.polygon(
            [(x1, y0 + depth // 2), (x1 + depth, y0), (x1 + depth, y1 - depth // 2), (x1, y1)],
            fill=_shade_color(primary, 0.78),
        )
        # Top face
        draw.polygon(
            [(x0, y0 + depth // 2), (x0 + depth, y0), (x1 + depth, y0), (x1, y0 + depth // 2)],
            fill=_shade_color(primary, 1.12),
        )
        _draw_label(draw, (x0 + bw // 10, y0 + depth // 2 + bh // 7, x1 - bw // 10, y1 - bh // 8), rng, primary)

    elif archetype == "cup":
        # Tapered iced coffee / bubble tea cup + lid + angled straw
        top_w = int(s * rng.uniform(0.38, 0.48))
        bot_w = int(top_w * rng.uniform(0.62, 0.74))
        ch = int(s * rng.uniform(0.50, 0.62))
        y1 = int(s * 0.87)
        y0 = y1 - ch
        # Angled straw
        straw_col = _rand_color(rng, 30, 220)
        draw.line([cx + 4, y0, cx + int(top_w * 0.22), y0 - int(ch * 0.28)], fill=straw_col, width=max(6, s // 28))
        # Tapered body
        draw.polygon(
            [
                (cx - top_w // 2, y0),
                (cx + top_w // 2, y0),
                (cx + bot_w // 2, y1),
                (cx - bot_w // 2, y1),
            ],
            fill=primary,
        )
        # Dome or flat lid
        lid_col = (242, 245, 248)
        draw.rounded_rectangle(
            [cx - top_w // 2 - 6, y0 - ch // 8, cx + top_w // 2 + 6, y0 + ch // 18],
            radius=max(6, ch // 16),
            fill=lid_col,
        )
        _draw_label(draw, (cx - bot_w // 2 + 4, y0 + ch // 4, cx + bot_w // 2 - 4, y1 - ch // 5), rng, primary)

    elif archetype == "pouch":
        pw = int(s * rng.uniform(0.44, 0.56))
        ph = int(s * rng.uniform(0.56, 0.70))
        x0, x1 = cx - pw // 2, cx + pw // 2
        y1 = int(s * 0.86)
        y0 = y1 - ph
        draw.rounded_rectangle([x0, y0, x1, y1], radius=max(10, pw // 6), fill=primary)
        draw.rectangle([x0, y0, x1, y0 + ph // 11], fill=_shade_color(primary, 0.82))
        _draw_label(draw, (x0 + pw // 8, y0 + ph // 5, x1 - pw // 8, y1 - ph // 6), rng, primary)

    elif archetype == "jar":
        jw = int(s * rng.uniform(0.44, 0.58))
        jh = int(s * rng.uniform(0.42, 0.54))
        x0, x1 = cx - jw // 2, cx + jw // 2
        y1 = int(s * 0.85)
        y0 = y1 - jh
        lid_h = max(10, jh // 5)
        draw.rounded_rectangle([x0, y0 + lid_h // 2, x1, y1], radius=max(10, jw // 6), fill=primary)
        draw.rounded_rectangle([x0 + 4, y0, x1 - 4, y0 + lid_h], radius=max(4, lid_h // 3), fill=cap_col)
        _draw_label(draw, (x0 + jw // 9, y0 + lid_h + jh // 10, x1 - jw // 9, y1 - jh // 8), rng, primary)

    else:
        # Tote bag / product with handle cut-out hole (tests interior hole segmentation!)
        bw = int(s * rng.uniform(0.46, 0.58))
        bh = int(s * rng.uniform(0.44, 0.56))
        x0, x1 = cx - bw // 2, cx + bw // 2
        y1 = int(s * 0.86)
        y0 = y1 - bh
        handle_r = int(bw * 0.24)
        stroke = max(8, s // 26)
        draw.arc(
            [cx - handle_r, y0 - handle_r, cx + handle_r, y0 + handle_r],
            start=180,
            end=360,
            fill=cap_col,
            width=stroke,
        )
        draw.rounded_rectangle([x0, y0, x1, y1], radius=max(8, bw // 10), fill=primary)
        _draw_label(draw, (x0 + bw // 7, y0 + bh // 5, x1 - bw // 7, y1 - bh // 6), rng, primary)

    # Rotate + scale down smoothly with LANCZOS so edges carry realistic partial alpha.
    angle = rng.uniform(-16.0, 16.0)
    scale = rng.uniform(0.55, 0.92)
    target = max(64, int(canvas_size * scale))
    img = img.rotate(angle, resample=Image.Resampling.BICUBIC, expand=True)
    bbox = img.getbbox()
    if bbox is not None:
        img = img.crop(bbox)
    w, h = img.size
    ratio = min(target / max(1, w), target / max(1, h))
    img = img.resize(
        (max(16, int(w * ratio)), max(16, int(h * ratio))),
        Image.Resampling.LANCZOS,
    )
    return img


def _compose_scene(size: int, rng: random.Random) -> tuple[Image.Image, Image.Image]:
    """Composes product onto cluttered background + realistic cast surface shadow."""
    bg = _make_background(size, rng).convert("RGBA")
    fg = _synthesize_product(size, rng)

    fw, fh = fg.size
    max_dx = max(1, size - fw)
    max_dy = max(1, size - fh)
    ox = rng.randint(0, max_dx) if max_dx > 1 else 0
    oy = rng.randint(max(0, size // 12), max_dy)

    # Create a hard or soft cast shadow on the table behind the object:
    # Crucial: background gets shadow pixels, ground-truth alpha mask EXCLUDES table shadow!
    if rng.random() < 0.82:
        shadow_layer = Image.new("RGBA", (size, size), (0, 0, 0, 0))
        sd = ImageDraw.Draw(shadow_layer)
        sw = int(fw * rng.uniform(0.75, 1.15))
        sh = max(8, int(fh * rng.uniform(0.08, 0.20)))
        sx = ox + fw // 2 - sw // 2 + rng.randint(-fw // 6, fw // 6)
        sy = oy + fh - sh // 2 + rng.randint(-2, 6)
        sd.ellipse(
            [sx, sy, sx + sw, sy + sh],
            fill=(15, 18, 16, rng.randint(45, 115)),
        )
        shadow_layer = shadow_layer.filter(
            ImageFilter.GaussianBlur(radius=rng.uniform(2.5, 7.0))
        )
        bg = Image.alpha_composite(bg, shadow_layer)

    fg_canvas = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    fg_canvas.paste(fg, (ox, oy), fg)

    composed = Image.alpha_composite(bg, fg_canvas).convert("RGB")
    alpha = fg_canvas.getchannel("A")

    # Mild camera/lighting augmentations matching phone product photos.
    if rng.random() < 0.7:
        composed = ImageEnhance.Brightness(composed).enhance(rng.uniform(0.84, 1.16))
        composed = ImageEnhance.Contrast(composed).enhance(rng.uniform(0.88, 1.15))
        composed = ImageEnhance.Color(composed).enhance(rng.uniform(0.88, 1.16))
    if rng.random() < 0.3:
        composed = composed.filter(ImageFilter.GaussianBlur(radius=rng.uniform(0.3, 0.9)))

    return composed, alpha


class ProductMattingDataset(Dataset):
    """Dataset mixing real user-labeled product pairs with procedural studio scenes."""

    def __init__(
        self,
        *,
        num_samples: int,
        img_size: int = 320,
        custom_dir: Path | None = None,
        seed: int = 42,
        is_train: bool = True,
    ) -> None:
        self.num_samples = num_samples
        self.img_size = img_size
        self.seed = seed
        self.is_train = is_train
        self.custom_pairs = discover_custom_pairs(custom_dir) if custom_dir else []

    def __len__(self) -> int:
        return self.num_samples

    def _load_custom(self, idx: int, rng: random.Random) -> tuple[Image.Image, Image.Image]:
        img_path, mask_path = self.custom_pairs[idx % len(self.custom_pairs)]
        img = Image.open(img_path).convert("RGB")
        mask = Image.open(mask_path).convert("L")
        if img.size != mask.size:
            mask = mask.resize(img.size, Image.Resampling.BILINEAR)

        if self.is_train:
            if rng.random() < 0.5:
                img = img.transpose(Image.Transpose.FLIP_LEFT_RIGHT)
                mask = mask.transpose(Image.Transpose.FLIP_LEFT_RIGHT)
            angle = rng.uniform(-12.0, 12.0)
            img = img.rotate(angle, resample=Image.Resampling.BILINEAR, fillcolor=(255, 255, 255))
            mask = mask.rotate(angle, resample=Image.Resampling.BILINEAR, fillcolor=0)
            img = ImageEnhance.Brightness(img).enhance(rng.uniform(0.88, 1.12))
            img = ImageEnhance.Contrast(img).enhance(rng.uniform(0.90, 1.12))

        img = img.resize((self.img_size, self.img_size), Image.Resampling.BILINEAR)
        mask = mask.resize((self.img_size, self.img_size), Image.Resampling.BILINEAR)
        return img, mask

    def __getitem__(self, idx: int) -> tuple[torch.Tensor, torch.Tensor]:
        # Deterministic per-index RNG for validation; varied epoch seeds if caller wants.
        rng = random.Random(self.seed * 100003 + idx)
        if self.custom_pairs and (idx < len(self.custom_pairs) or rng.random() < 0.35):
            img, mask = self._load_custom(idx, rng)
        else:
            img, mask = _compose_scene(self.img_size, rng)

        img_np = np.asarray(img, dtype=np.float32) / 255.0
        mask_np = np.asarray(mask, dtype=np.float32) / 255.0

        img_t = torch.from_numpy(img_np).permute(2, 0, 1).contiguous()
        mask_t = torch.from_numpy(mask_np).unsqueeze(0).contiguous()
        return img_t, mask_t
