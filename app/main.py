import json
import logging
import os
import time
from pathlib import Path
from uuid import uuid4

from fastapi import FastAPI, HTTPException, Request
from fastapi import Path as ApiPath
from fastapi.responses import FileResponse
from fastapi.staticfiles import StaticFiles

from app.results import RESULTS
from app.telemetry import configure_telemetry

VERSION = os.getenv("APP_VERSION", "dev")
ENVIRONMENT = os.getenv("APP_ENV", "local")

BASE_DIR = Path(__file__).resolve().parent

logging.basicConfig(level=logging.INFO, format="%(message)s")
logger = logging.getLogger("exam-results")

app = FastAPI(
    title="Exam Results API",
    version=VERSION,
)

app.mount(
    "/static",
    StaticFiles(directory=BASE_DIR / "static"),
    name="static",
)


@app.middleware("http")
async def request_logging(request: Request, call_next):
    request_id = str(uuid4())
    start = time.perf_counter()
    status_code = 500

    try:
        response = await call_next(request)
        status_code = response.status_code
        response.headers["X-Request-ID"] = request_id
        return response

    finally:
        duration = (time.perf_counter() - start) * 1000
        route = request.scope.get("route")

        logger.info(
            json.dumps(
                {
                    "request_id": request_id,
                    "method": request.method,
                    "route": getattr(route, "path", "unmatched"),
                    "status_code": status_code,
                    "duration_ms": round(duration, 2),
                    "environment": ENVIRONMENT,
                    "version": VERSION,
                }
            )
        )


@app.get("/", include_in_schema=False)
async def home():
    return FileResponse(BASE_DIR / "static" / "index.html")


@app.get("/health/live")
async def liveness():
    return {"status": "alive"}


@app.get("/health/ready")
async def readiness():
    if not RESULTS:
        raise HTTPException(
            status_code=503,
            detail="Results unavailable",
        )

    return {"status": "ready"}


@app.get("/version")
async def version():
    return {
        "version": VERSION,
        "environment": ENVIRONMENT,
    }


@app.get("/api/results/{candidate_id}")
async def get_result(
    candidate_id: str = ApiPath(pattern=r"^[0-9]{6}$"),
):
    result = RESULTS.get(candidate_id)

    if result is None:
        raise HTTPException(
            status_code=404,
            detail="Candidate not found",
        )

    return {
        "candidate_id": candidate_id,
        **result,
    }


configure_telemetry(app)
