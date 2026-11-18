"""End-to-end tests for PyTorch model, training pipeline, studio enhancer & FastAPI."""

from __future__ import annotations

import base64
import io
import random
from pathlib import Path

from fastapi.testclient import TestClient
import numpy as np
from PIL import Image
import torch

from ai_studio.dataset import ProductMattingDataset, _compose_scene
from ai_studio.enhancer import ProductStudioEnhancer
from ai_studio.model import ProductMatteNet, load_checkpoint, save_checkpoint
from ai_studio.server import create_app
from ai_studio.train import MatteCompositeLoss, train_model


def _make_sample_png(size: int = 256) -> bytes:
    img, _ = _compose_scene(size, random.Random(123))
    buf = io.BytesIO()
    img.save(buf, format="PNG")
    return buf.getvalue()


def test_dataset_shapes_and_mask_range(tmp_path: Path) -> None:
    ds = ProductMattingDataset(num_samples=4, img_size=192, seed=7)
    assert len(ds) == 4
    img, mask = ds[0]
    assert img.shape == (3, 192, 192)
    assert mask.shape == (1, 192, 192)
    assert 0.0 <= float(img.min()) <= float(img.max()) <= 1.0
    assert 0.0 <= float(mask.min()) <= float(mask.max()) <= 1.0
    # Foreground occupies a realistic fraction of the canvas
    fg_frac = float((mask >= 0.5).float().mean())
    assert 0.03 < fg_frac < 0.90


def test_model_forward_backward_and_checkpoint_roundtrip(tmp_path: Path) -> None:
    model = ProductMatteNet(pretrained_backbone=False)
    criterion = MatteCompositeLoss()
    x = torch.rand(2, 3, 128, 128)
    y = (torch.rand(2, 1, 128, 128) > 0.5).float()

    out = model(x)
    assert out["alpha"].shape == (2, 1, 128, 128)
    assert out["edge"].shape == (2, 1, 128, 128)
    loss, parts = criterion(out, y)
    assert loss.item() > 0.0
    assert {"total", "bce", "dice", "l1", "grad", "edge"} <= set(parts.keys())
    loss.backward()

    ckpt = tmp_path / "test_ckpt.pt"
    save_checkpoint(ckpt, model, epoch=1, img_size=128, metrics={"iou": 0.85})
    reloaded, meta = load_checkpoint(ckpt, torch.device("cpu"))
    assert meta["epoch"] == 1
    assert meta["metrics"]["iou"] == 0.85
    with torch.no_grad():
        reloaded_out = reloaded(x)["alpha"]
    assert reloaded_out.shape == (2, 1, 128, 128)


def test_training_pipeline_runs_and_saves_metrics(tmp_path: Path) -> None:
    ckpt = tmp_path / "best.pt"
    metrics_file = tmp_path / "metrics.json"
    summary = train_model(
        epochs=2,
        train_samples=16,
        val_samples=8,
        batch_size=4,
        img_size=128,
        device_name="cpu",
        pretrained=False,
        ckpt_path=ckpt,
        metrics_path=metrics_file,
    )
    assert ckpt.is_file()
    assert metrics_file.is_file()
    assert len(summary["history"]) == 2
    assert 0.0 <= summary["best_metrics"]["iou"] <= 1.0


def test_studio_enhancer_renders_pure_white_studio_output() -> None:
    enhancer = ProductStudioEnhancer(checkpoint_path=None, device="cpu", infer_size=192)
    raw_png = _make_sample_png(256)
    res = enhancer.clean_image(raw_png, canvas_size=512, tta=False)
    assert res.width == 512
    assert res.height == 512

    out_img = Image.open(io.BytesIO(res.png_bytes)).convert("RGB")
    assert out_img.size == (512, 512)
    arr = np.asarray(out_img)
    # Four studio corners must be pure white (#FFFFFF)
    for y, x in [(4, 4), (4, 507), (507, 4), (507, 507)]:
        assert tuple(int(c) for c in arr[y, x]) == (255, 255, 255)


def test_fastapi_health_and_clean_product_endpoints() -> None:
    app = create_app()
    client = TestClient(app)

    h = client.get("/health")
    assert h.status_code == 200
    assert h.json()["status"] == "ok"

    raw_png = _make_sample_png(224)
    b64 = base64.b64encode(raw_png).decode("ascii")

    # 1) JSON API (Flutter AiImageService contract)
    r_json = client.post(
        "/v1/clean-product",
        json={"imageBase64": b64, "canvasSize": 384, "tta": False},
    )
    assert r_json.status_code == 200
    body = r_json.json()
    assert body["backend"] == "pythonStudio"
    assert body["width"] == 384
    assert body["height"] == 384
    decoded = Image.open(io.BytesIO(base64.b64decode(body["imageBase64"])))
    assert decoded.size == (384, 384)

    # 2) Multipart form upload + binary PNG response
    r_mp = client.post(
        "/v1/clean-product?format=png&canvasSize=320&tta=false",
        files={"file": ("sample.png", raw_png, "image/png")},
    )
    assert r_mp.status_code == 200
    assert r_mp.headers["content-type"].startswith("image/png")
    mp_img = Image.open(io.BytesIO(r_mp.content))
    assert mp_img.size == (320, 320)
