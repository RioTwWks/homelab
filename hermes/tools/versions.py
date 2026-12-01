#!/usr/bin/env python3
import asyncio
from _cli import run_main
from _runtime import init_runtime

def main(args):
    init_runtime()
    from homelab_tools.cache import RedisCache
    from homelab_tools.versions import fetch_latest_version
    return asyncio.run(fetch_latest_version(user_text=args.text, cache=RedisCache.from_env()))

if __name__ == "__main__":
    run_main("versions", main)
