"""System Control API — режимы homelab + health-пробы для дашборда.

Не-чатовый системный слой: переключение AI / Gaming / Media и server-side пробы
сервисов из docker-сети (чтобы браузер не упирался в CORS).
Чат/голос — в Hermes (OpenAI-совместимый API-сервер).
"""
import os
import time
from typing import Any

import httpx
from fastapi import FastAPI
from pydantic import BaseModel, Field

from app.homelab_mode import HomelabModeName, VALID_MODES, read_state, set_mode
from app.redis_cache import RedisCache

app = FastAPI(title="system-api", version="0.1.0")


@app.get("/healthz")
def healthz() -> dict[str, Any]:
    return {"ok": True, "ts": int(time.time())}


@app.get("/")
def root() -> dict[str, Any]:
    return {
        "name": "system-api",
        "ok": True,
        "paths": {
            "health": "/healthz",
            "docs": "/docs",
            "system_status": "/v1/system/status",
            "system_services": "/v1/system/services",
            "homelab_mode": "/v1/system/homelab-mode",
        },
    }


@app.get("/v1/system/status")
async def system_status() -> dict[str, Any]:
    """Lightweight status: check reachability of known backend services."""
    import asyncio

    checks: dict[str, str] = {}

    async def _probe(name: str, url: str) -> None:
        try:
            async with httpx.AsyncClient(timeout=3.0) as c:
                r = await c.get(url)
                checks[name] = "ok" if r.status_code < 500 else f"http {r.status_code}"
        except Exception as exc:
            checks[name] = f"error: {type(exc).__name__}"

    media_api = os.getenv("MEDIA_API_BASE_URL", "").strip()
    ha_url = os.getenv("HOME_ASSISTANT_URL", "").strip()
    ha_token = os.getenv("HOME_ASSISTANT_TOKEN", "").strip()
    ollama_url = os.getenv("OLLAMA_BASE_URL", "").strip()

    tasks = []
    # Redis
    try:
        cache = RedisCache.from_env()
        cache.client.ping()
        checks["redis"] = "ok"
    except Exception as exc:
        checks["redis"] = f"error: {type(exc).__name__}"

    if media_api:
        tasks.append(_probe("media-api", f"{media_api.rstrip('/')}/healthz"))
    if ha_url and ha_token:
        tasks.append(_probe("home-assistant", f"{ha_url.rstrip('/')}/api/"))
    if ollama_url:
        tasks.append(_probe("ollama", f"{ollama_url.rstrip('/')}/api/tags"))

    if tasks:
        await asyncio.gather(*tasks)

    return {
        "ok": True,
        "ts": int(time.time()),
        "services": checks,
        "models": {
            "fast": os.getenv("OLLAMA_MODEL_FAST", ""),
            "chat": os.getenv("OLLAMA_MODEL_CHAT", ""),
        },
    }


class ServiceProbeItem(BaseModel):
    name: str = Field(..., max_length=64)
    url: str | None = Field(default=None, max_length=512)


@app.post("/v1/system/services")
async def probe_services(req: list[ServiceProbeItem]) -> dict[str, Any]:
    """Probe arbitrary service URLs; returns { name: "ok" | "error: ..." } for dashboard."""
    import asyncio

    results: dict[str, str] = {}

    async def _probe(item: ServiceProbeItem) -> None:
        url = (item.url or "").strip()
        name = (item.name or "").strip().lower()

        # Built-in: redis — ping via RedisCache
        if not url and name == "redis":
            try:
                cache = RedisCache.from_env()
                cache.client.ping()
                results[item.name] = "ok"
            except Exception as exc:
                results[item.name] = f"error: {type(exc).__name__}"
            return

        # Built-in: ollama — GET from OLLAMA_BASE_URL
        if not url and name == "ollama":
            ollama_url = os.getenv("OLLAMA_BASE_URL", "").strip()
            if not ollama_url:
                results[item.name] = "error: OLLAMA_BASE_URL not set"
                return
            url = f"{ollama_url.rstrip('/')}/api/tags"

        if not url:
            results[item.name] = "skip"
            return
        try:
            async with httpx.AsyncClient(timeout=3.0) as c:
                r = await c.get(url)
                results[item.name] = "ok" if r.status_code < 500 else f"http {r.status_code}"
        except Exception as exc:
            results[item.name] = f"error: {type(exc).__name__}"

    await asyncio.gather(*(_probe(item) for item in req[:64]))
    return {"ok": True, "ts": int(time.time()), "services": results}


class HomelabModeRequest(BaseModel):
    mode: HomelabModeName


@app.get("/v1/system/homelab-mode")
def get_homelab_mode() -> dict[str, Any]:
    return {"ok": True, "ts": int(time.time()), "modes": sorted(VALID_MODES), "state": read_state()}


@app.post("/v1/system/homelab-mode")
async def post_homelab_mode(req: HomelabModeRequest) -> dict[str, Any]:
    return await set_mode(req.mode)
