# KBI Python AI Product Studio

PyTorch segmentation & studio enhancement pipeline for **Kampuchea Business Intelligence** Stock product photography.

## Architecture
- **`ai_studio/model.py` (`ProductMatteNet`)**: Pretrained `MobileNetV3-Large` multi-scale encoder + Atrous Spatial Pyramid Pooling (ASPP) bridge + Squeeze-and-Excite attention U-Net decoder + RGB/Sobel full-resolution edge refiner (`alpha` + `edge` dual heads).
- **`ai_studio/dataset.py` (`ProductMattingDataset`)**: Hybrid pipeline combining real labeled shop photos (`ai_studio/data/custom/images` & `masks`) with a procedural retail product composer (bottles, cans, boxes, iced cups with straws, pouches, jars, and handle-cutout bags over cluttered tables/walls with cast shadows and lighting jitter).
- **`ai_studio/train.py`**: Trains on Apple MPS / CUDA / CPU using a composite `BCE + SoftDice + L1 + Sobel Gradient L1 + Boundary Edge BCE` loss with discriminative encoder/decoder learning rates and cosine annealing. Saves `ai_studio/checkpoints/product_matte_best.pt` + `metrics.json`.
- **`ai_studio/enhancer.py` (`ProductStudioEnhancer`)**: Test-time horizontal-flip averaging, connected-component cleanup (removes background specks & pinholes while keeping handle openings), Fast Guided Alpha Filtering snapped to RGB luminance edges, background color-spill decontamination, foreground-only studio lighting polish, and `1024×1024` pure `#FFFFFF` framing with subtle studio contact shadow.
- **`ai_studio/server.py`**: FastAPI service (`GET /health`, `POST /v1/clean-product`) automatically consumed by Flutter's `AiImageService`.

## Commands
Run Python tests:
```bash
ai_studio/.venv/bin/python -m pytest -v ai_studio/tests/test_pipeline.py
```

Train / fine-tune the PyTorch model:
```bash
ai_studio/.venv/bin/python -m ai_studio.train --epochs 10 --train-samples 512 --val-samples 96 --img-size 256
```

Start the FastAPI AI Studio server (`127.0.0.1:8765`):
```bash
./ai_studio/start.sh
```

Batch-clean a local folder of product photos via CLI:
```bash
ai_studio/.venv/bin/python -m ai_studio.cli path/to/photos -o path/to/cleaned_pngs
```
