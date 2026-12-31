FROM python:3.12-slim AS builder

WORKDIR /build
COPY requirements-runtime.txt .
RUN pip install --no-cache-dir --prefix=/install --only-binary=:all: --require-hashes -r requirements-runtime.txt

FROM python:3.12-slim AS runtime

ENV PYTHONDONTWRITEBYTECODE=1 \
    PYTHONUNBUFFERED=1

RUN groupadd --system --gid 10001 app \
    && useradd --system --uid 10001 --gid app --no-create-home --shell /usr/sbin/nologin app

WORKDIR /app
COPY --from=builder /install /usr/local
COPY --chown=app:app app ./app

LABEL org.opencontainers.image.source="https://github.com/salah390/todo-devops"

USER app
EXPOSE 8000
CMD ["uvicorn", "app.main:app", "--host", "0.0.0.0", "--port", "8000"]
