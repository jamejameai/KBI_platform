FROM python:3.12-slim

WORKDIR /app

# System dependencies for PIL / OpenCV / Scipy and healthcheck curl
RUN apt-get update && apt-get install -y --no-install-recommends \
    curl \
    libgomp1 \
    && rm -rf /var/lib/apt/lists/*

# Install PyTorch CPU + torchvision first to keep image lean and cache friendly
COPY ai_studio/requirements.txt ./
RUN pip install --no-cache-dir --upgrade pip && \
    pip install --no-cache-dir --extra-index-url https://download.pytorch.org/whl/cpu -r requirements.txt

# Copy application source & trained weights
COPY ai_studio ./ai_studio

ENV KBI_STUDIO_HOST=0.0.0.0
ENV KBI_STUDIO_PORT=8765
ENV PYTHONUNBUFFERED=1

EXPOSE 8765

HEALTHCHECK --interval=10s --timeout=5s --start-period=5s --retries=3 \
  CMD curl -f http://localhost:8765/health || exit 1

CMD ["python", "-m", "uvicorn", "ai_studio.server:app", "--host", "0.0.0.0", "--port", "8765"]
