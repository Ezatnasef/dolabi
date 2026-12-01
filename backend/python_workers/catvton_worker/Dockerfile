FROM python:3.13.16-slim-bookworm

ENV PYTHONDONTWRITEBYTECODE=1 \
    PYTHONUNBUFFERED=1 \
    USE_TF=0 \
    USE_FLAX=0 \
    MODEL_CACHE_DIR=/var/cache/catvton

WORKDIR /app
RUN apt-get update \
    && apt-get install -y --no-install-recommends build-essential git libgl1 libglib2.0-0 \
    && rm -rf /var/lib/apt/lists/* \
    && useradd --create-home --uid 10001 worker \
    && mkdir -p /var/cache/catvton \
    && chown -R worker:worker /app /var/cache/catvton

COPY requirements.lock /app/requirements.lock
RUN pip install --no-cache-dir --index-url https://download.pytorch.org/whl/cu130 \
      torch==2.11.0+cu130 torchvision==0.26.0+cu130 \
    && pip install --no-cache-dir -r /app/requirements.lock

COPY app /app/app
USER worker
EXPOSE 8080
HEALTHCHECK --interval=30s --timeout=3s --start-period=60s \
  CMD python -c "import urllib.request; urllib.request.urlopen('http://127.0.0.1:8080/health/live', timeout=2)"
CMD ["python", "-m", "app.main"]
