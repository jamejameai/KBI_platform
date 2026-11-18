"""FastAPI microservice exposing ProductStudioEnhancer for Flutter & KBI apps."""

from __future__ import annotations

import base64
import os
from functools import lru_cache
from pathlib import Path

from fastapi import FastAPI, HTTPException, Query, Request, Response
from fastapi.middleware.cors import CORSMiddleware
from pydantic import BaseModel

from .enhancer import DEFAULT_CKPT_PATH, ProductStudioEnhancer


class CleanProductJsonRequest(BaseModel):
    imageBase64: str
    background: str = "#FFFFFF"
    task: str = "remove_background_white_studio"
    canvasSize: int = 1024
    tta: bool = True


class CleanProductJsonResponse(BaseModel):
    imageBase64: str
    backend: str = "pythonStudio"
    width: int
    height: int
    foregroundRatio: float
    inferenceMs: float
    modelVersion: str
    device: str
    developer: str = "Choeurn Tekchas (JJ)"


@lru_cache(maxsize=1)
def get_enhancer() -> ProductStudioEnhancer:
    ckpt = os.environ.get("KBI_STUDIO_CKPT")
    ckpt_path = Path(ckpt) if ckpt else DEFAULT_CKPT_PATH
    return ProductStudioEnhancer(checkpoint_path=ckpt_path)


def create_app() -> FastAPI:
    app = FastAPI(
        title="KBI Python AI Product Studio",
        version="1.0.0",
        description="PyTorch ProductMatteNet background removal & white-studio enhancement service",
    )
    app.add_middleware(
        CORSMiddleware,
        allow_origins=["*"],
        allow_methods=["*"],
        allow_headers=["*"],
    )

    @app.get("/health")
    @app.get("/v1/health")
    def health() -> dict:
        enh = get_enhancer()
        return {
            "status": "ok",
            "modelLoaded": enh.model_loaded,
            "modelVersion": enh.model_version,
            "device": enh.device.type,
            "inferSize": enh.infer_size,
            "metrics": enh.metrics,
            "developer": enh.developer_profile.get("display_name", "Choeurn Tekchas (JJ)"),
            "role": enh.developer_profile.get("role", "Software Engineer"),
            "developerProfile": enh.developer_profile,
        }

    @app.get("/v1/developer")
    @app.get("/developer")
    def developer() -> dict:
        enh = get_enhancer()
        return {
            "ok": True,
            **enh.developer_profile,
        }

    @app.post("/v1/clean-product")
    @app.post("/clean-product")
    async def clean_product(
        request: Request,
        format: str = Query(default="json", pattern="^(json|png)$"),
        canvasSize: int = Query(default=1024, ge=256, le=2048),
        tta: bool = Query(default=True),
    ):
        enh = get_enhancer()
        ctype = (request.headers.get("content-type") or "").lower()

        if "multipart/form-data" in ctype:
            form = await request.form()
            upload = form.get("file") or form.get("image")
            if upload is None or not hasattr(upload, "read"):
                raise HTTPException(status_code=400, detail="Missing 'file' upload")
            raw_bytes = await upload.read()
        elif "application/json" in ctype or not ctype:
            try:
                payload = await request.json()
            except Exception as exc:
                raise HTTPException(status_code=400, detail=f"Invalid JSON: {exc}") from exc
            req = CleanProductJsonRequest(**payload)
            b64 = req.imageBase64
            if "," in b64 and b64.startswith("data:"):
                b64 = b64.split(",", 1)[1]
            try:
                raw_bytes = base64.b64decode(b64, validate=True)
            except Exception as exc:
                raise HTTPException(status_code=400, detail=f"Invalid imageBase64: {exc}") from exc
            canvasSize = max(256, min(2048, req.canvasSize))
            tta = req.tta
        else:
            raw_bytes = await request.body()

        if not raw_bytes:
            raise HTTPException(status_code=400, detail="Empty image payload")

        try:
            res = enh.clean_image(raw_bytes, canvas_size=canvasSize, tta=tta)
        except Exception as exc:
            raise HTTPException(status_code=400, detail=f"Failed to process image: {exc}") from exc

        if format == "png":
            return Response(content=res.png_bytes, media_type="image/png")

        return CleanProductJsonResponse(
            imageBase64=base64.b64encode(res.png_bytes).decode("ascii"),
            width=res.width,
            height=res.height,
            foregroundRatio=res.foreground_ratio,
            inferenceMs=res.inference_ms,
            modelVersion=res.model_version,
            device=res.device,
        )

    return app


app = create_app()
