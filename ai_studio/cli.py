"""CLI utility for batch-cleaning retail product images with ProductStudioEnhancer."""

from __future__ import annotations

import argparse
from pathlib import Path

from .dataset import IMAGE_EXTS
from .enhancer import DEFAULT_CKPT_PATH, ProductStudioEnhancer


def main() -> None:
    parser = argparse.ArgumentParser(description="Clean product photos to studio white PNGs")
    parser.add_argument("input", type=Path, help="Input image file or directory")
    parser.add_argument("-o", "--output", type=Path, required=True, help="Output PNG path or directory")
    parser.add_argument("--ckpt", type=Path, default=DEFAULT_CKPT_PATH)
    parser.add_argument("--canvas-size", type=int, default=1024)
    parser.add_argument("--no-tta", action="store_true")
    parser.add_argument("--no-shadow", action="store_true")
    args = parser.parse_args()

    enhancer = ProductStudioEnhancer(checkpoint_path=args.ckpt)

    if args.input.is_dir():
        args.output.mkdir(parents=True, exist_ok=True)
        files = [p for p in sorted(args.input.iterdir()) if p.suffix.lower() in IMAGE_EXTS]
        for src in files:
            res = enhancer.clean_image(
                src.read_bytes(),
                canvas_size=args.canvas_size,
                tta=not args.no_tta,
                add_contact_shadow=not args.no_shadow,
            )
            dst = args.output / f"{src.stem}_studio.png"
            dst.write_bytes(res.png_bytes)
            print(
                f"Cleaned {src.name} -> {dst} "
                f"({res.inference_ms:.1f}ms, fg={res.foreground_ratio:.2%}, {res.device})"
            )
    else:
        args.output.parent.mkdir(parents=True, exist_ok=True)
        res = enhancer.clean_image(
            args.input.read_bytes(),
            canvas_size=args.canvas_size,
            tta=not args.no_tta,
            add_contact_shadow=not args.no_shadow,
        )
        args.output.write_bytes(res.png_bytes)
        print(
            f"Cleaned {args.input} -> {args.output} "
            f"({res.inference_ms:.1f}ms, fg={res.foreground_ratio:.2%}, {res.device})"
        )


if __name__ == "__main__":
    main()
