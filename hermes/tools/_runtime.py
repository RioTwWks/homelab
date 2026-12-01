from __future__ import annotations
import os, sys
from pathlib import Path

def tools_dir() -> Path:
    """Directory with the CLI wrappers (hermes/tools)."""
    return Path(__file__).resolve().parent

def hermes_dir() -> Path:
    """Directory containing the `homelab_tools` package (hermes/)."""
    return Path(__file__).resolve().parents[1]

def repo_root() -> Path:
    if os.environ.get("HOMELAB_ROOT"):
        return Path(os.environ["HOMELAB_ROOT"]).expanduser().resolve()
    return Path(__file__).resolve().parents[2]

def init_runtime() -> None:
    # Make `_cli`/`_runtime` (siblings) and `homelab_tools` importable.
    for d in (tools_dir(), hermes_dir()):
        if str(d) not in sys.path:
            sys.path.insert(0, str(d))

    root = repo_root()
    env = root / ".env"
    if env.is_file():
        for line in env.read_text(encoding="utf-8").splitlines():
            line = line.strip()
            if line and not line.startswith("#") and "=" in line:
                k, _, v = line.partition("=")
                os.environ.setdefault(k.strip(), v.strip().strip('"').strip("'"))
    os.environ.setdefault("REDIS_URL", "redis://127.0.0.1:6379/0")
    os.environ.setdefault("MEDIA_API_BASE_URL", "http://127.0.0.1:8090")
    if not os.environ.get("SEARXNG_BASE_URL") or "searxng:" in os.environ.get("SEARXNG_BASE_URL", ""):
        os.environ.setdefault("SEARXNG_BASE_URL", "http://127.0.0.1:18081")
    if os.environ.get("HOME_ASSISTANT_URL"):
        os.environ["HOME_ASSISTANT_URL"] = os.environ["HOME_ASSISTANT_URL"].replace("host.docker.internal", "127.0.0.1")
