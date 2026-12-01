---
name: Docker Compose (homelab)
description: Правила работы с docker-compose в homelab — профили, порты, RAID override, host wiring, SearXNG, Immich ML pin
---

# Docker Compose

## Базовый стек (без профиля)

`redis`, `qdrant`, `mqtt`, `system-api` (18080→8080), `media-api` (8090)

## Профили

| Profile | Сервисы | Порт |
|---------|---------|------|
| `ha` | homeassistant | 8123 |
| `ui` | web-ui (nginx) | 18079 |
| `storage` | nextcloud + db | 18082 |
| `photos` | immich stack | 18083 |
| `torrents` | qbittorrent, stremio, torrserver, jacred | 18084+ |
| `gitlab` | gitlab, runner | 18090 |
| `monitoring` | prometheus, grafana, node-exporter, blackbox-exporter | 18091, 19090 |
| `search` | searxng | 18081 |

Пример: `docker compose --profile ui --profile ha up -d`

## Override-файлы RAID

`docker-compose.raid.example.yml` и `docker-compose.raid-full.example.yml` — **только overrides volumes**.

```bash
cp docker-compose.raid.example.yml docker-compose.override.yml
# или
docker compose -f docker-compose.yml -f docker-compose.raid.example.yml config
```

## system-api ↔ host

- `extra_hosts: host.docker.internal:host-gateway`
- `OLLAMA_BASE_URL=http://host.docker.internal:11434`
- `MEDIA_API_BASE_URL=http://media-api:8090` (внутри compose network)

## SearXNG

Из контейнера system-api: `SEARXNG_BASE_URL=http://searxng:8080` (не localhost).

## Immich ML

Пин версии: `IMMICH_ML_VERSION=v1.141.1` — тег `release` может ломаться.

## nginx UI

`web-ui.nginx.conf`: `/api/` → `system-api:8080`, статика из `web_ui/`.
