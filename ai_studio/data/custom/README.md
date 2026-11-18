# Custom Training Pairs (Optional)

Drop real labeled product photos here to fine-tune `ProductMatteNet` on your own shop items:

- `ai_studio/data/custom/images/<product_id>.jpg` (or `.png`, `.webp`)
- `ai_studio/data/custom/masks/<product_id>.png` (grayscale matte: `255` = product, `0` = background)

Then run:
```bash
ai_studio/.venv/bin/python -m ai_studio.train --epochs 12 --train-samples 600 --img-size 320
```
