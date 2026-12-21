# Stage 1 - Install production dependencies
FROM python:3.12-slim AS builder

COPY --from=ghcr.io/astral-sh/uv:0.13.15 /uv /usr/local/bin/uv

WORKDIR /app

ENV UV_NO_CACHE=1

COPY app/requirements.txt ./requirements.txt

RUN uv venv /app/.venv && \
    uv pip install --python /app/.venv/bin/python \
    -r requirements.txt


# Stage 2 - Production runtime
FROM python:3.12-slim AS runtime

ENV PYTHONDONTWRITEBYTECODE=1 \
    PYTHONUNBUFFERED=1 \
    PATH="/app/.venv/bin:$PATH"

WORKDIR /app

# Apply available system security updates
RUN apt-get update && \
    apt-get upgrade -y && \
    rm -rf /var/lib/apt/lists/*

# Create an unprivileged application user
RUN groupadd --gid 10001 appuser && \
    useradd --uid 10001 \
            --gid appuser \
            --no-create-home \
            --shell /usr/sbin/nologin \
            appuser

COPY --from=builder /app/.venv /app/.venv

COPY app/ ./app/

USER appuser

EXPOSE 8000

CMD ["uvicorn", "app.main:app", "--host", "0.0.0.0", "--port", "8000", "--no-access-log"]
