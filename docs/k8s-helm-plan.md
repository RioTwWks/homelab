# Kubernetes + Helm: план внедрения (K3s)

Статус: **план**. Цель — поэтапная миграция контейнеризированной части homelab с Docker Compose на Kubernetes (K3s) с управлением через Helm, без остановки голосового контура.

Текущая архитектура: `docs/architecture.md`. Установка хоста: `docs/platform.md`, `docs/install.md`. Оркестратор — Hermes на хосте (см. §3.1, `hermes/MIGRATION.md`).

## 1. Зачем

Docker Compose покрывает запуск сервисов на одном хосте, но с ростом числа профилей (`ha`, `storage`, `photos`, `torrents`, `gitlab`, `monitoring`, `search`, `voice`) появляются ограничения:

- **Self-healing**: K8s перезапускает упавшие контейнеры и следит за целевым состоянием (liveness/readiness probes) — важно для сервисов 24/7.
- **Декларативность и воспроизводимость**: вся конфигурация в Git (манифесты/values), восстановление с нуля — одна команда.
- **Helm как пакетный менеджер**: для Nextcloud, Home Assistant, Immich, qBittorrent, SearxNG, GitLab, Prometheus/Grafana есть зрелые community-чарты; настройка через `values.yaml` вместо ручного compose.
- **Изоляция и ресурсы**: namespaces, requests/limits, PriorityClass — контроль делёжки 32 GB RAM между LLM-нагрузкой и сервисами.

## 2. Выбор дистрибутива: K3s

Для одного mini PC (Ryzen AI 9 HX 370, 32 GB RAM) — **K3s**:

- сертифицированный CNCF, один бинарник (<100 МБ), низкое потребление RAM/CPU;
- из коробки: containerd, local-path-provisioner, Traefik (отключим или заменим), CoreDNS;
- SQLite вместо etcd по умолчанию (достаточно для single-node; на etcd можно перейти позже);
- легко ставится через существующий Ansible (`make install`-подход, см. `docs/install.md`).

Альтернативы (отклонены на старте): kubeadm — избыточно для одного узла; MicroK8s — snap-зависимость; Talos — отдельная ОС, ломает текущую модель «host-сервисы вне контейнеров».

## 3. Целевая архитектура (гибрид)

Гибрид сохраняется: часть сервисов остаётся на хосте из-за доступа к оборудованию.

### В кластер (K3s + Helm)

| Сервис | Чарт | Namespace | Профиль compose |
|---|---|---|---|
| Redis, Qdrant, MQTT | собственный `charts/homelab` | `homelab` | базовый |
| media-api (:8090) | собственный `charts/homelab` | `homelab` | базовый |
| system-api (:18080) | собственный `charts/homelab` | `homelab` | базовый |
| web-ui (:18079) | собственный `charts/homelab` | `homelab` | `ui` |
| Home Assistant | community | `home` | `ha` |
| Nextcloud | community | `storage` | `storage` |
| Immich | community | `photos` | `photos` |
| qBittorrent | community | `media` | `torrents` |
| SearxNG | community | `search` | `search` |
| GitLab (+ Runner) | официальный | `gitlab` | `gitlab` |
| Prometheus, Grafana, alertmanager | `kube-prometheus-stack` | `monitoring` | `monitoring` |
| ingress (Traefik или Caddy), cert-manager, Sealed Secrets | официальные | `kube-system`/`infra` | — |

### Остаётся на хосте (вне K8s)

- **Hermes Agent** (`hermes/`, :8642) — оркестратор ассистента: чат, intent, tools. Работает на хосте постоянно — ему нужны Ollama и голосовой контур. Миграция moltbot-api → Hermes завершена (`hermes/MIGRATION.md`).
- **Ollama** (`qwen3:4b`/`qwen3:8b`, :11434), **Whisper STT**, **TTS**, **wake word** — GPU (Radeon 890M) и аудиоустройства; проброс в K8s требует device plugin и усложняет отладку.
- **media executor** (:8091), **mode executor** (:8092), **Kodi/Stremio/браузер на HDMI**, **timer_worker** — прямой доступ к сессии/железу.

Связность «кластер → хост»: вместо `host.docker.internal` — `host.k3s.internal` (K3s ≥ v1.30 резолвит её на хост) либо `ExternalName`/статический IP хоста. Порты хостовых сервисов (11434, 8091, 8092, 8642) остаются прежними.

Связность «хост → кластер» (Hermes, host-tools): по тем же портам через NodePort/ingress (:18080, :8090); `hermes/tools/*` и skills не меняются — они работают по HTTP.

### 3.1 Оркестратор — Hermes на хосте (решено)

- Миграция moltbot-api → Hermes **завершена**: чат/голос/intent/tools живут в `hermes/` (`homelab_tools/`, `skills/`, `tools/`), `moltbot-api` удалён из репозитория. См. `hermes/MIGRATION.md`.
- **Hermes остаётся на хосте навсегда** — ему нужны Ollama, аудиоконтур и host tools. В кластер не переносится.
- От бывшего оркестратора остался **system-api** — системный слой (режимы AI/Gaming/Media + health-пробы дашборда, `/v1/system/*`). Это уже не оркестратор, поэтому переносится в кластер как обычный сервис ядра (фаза 1).
- **web-ui** в кластере проксирует `/api/v1/chat` → Hermes (`:8642`, хост), остальное `/api/*` → system-api (кластер).
- **Новая функциональность ассистента** идёт только в `hermes/skills` + `hermes/tools` — K8s-миграция это правило не меняет.

## 4. Структура репозитория (добавляется по фазам)

```
k8s/
  README.md                  # как поднять/обновить кластер
  charts/
    homelab/                 # чарт ядра: redis, qdrant, mqtt, media-api, system-api, web-ui
      Chart.yaml
      values.yaml            # порты, образы, ресурсы, env-имена (секреты — не здесь)
      templates/
  values/                    # values для community-чартов (ha.yaml, nextcloud.yaml, ...)
  namespaces/                # namespace-манифесты
  manifests/                 # PVC, создаваемые вручную (immich-library-pvc.yaml)
scripts/
  k8s-install.sh             # установка K3s + helm (или ansible-роль)
  k8s-validate.sh            # helm lint + kubeconform + helm template --dry-run
```

Правила не меняются: секреты только в `.env`/Sealed Secrets (зашифрованные — в Git, открытые — нет); новые env-переменные — по образцу `.env.example`; CI-тесты (`pytest`, `flutter analyze`) не трогаем.

## 5. Поэтапный план

### Фаза 0 — площадка (без переноса сервисов)

- Установить K3s на тот же хост рядом с Docker (порты не конфликтуют: K3s API :6443, compose-порты 18080+ сохраняются).
- Установить `kubectl`, `helm` (через Ansible или `scripts/k8s-install.sh`).
- Снапшот/бэкап по `docs/backup.md` перед любыми изменениями.
- **Критерий выхода**: `kubectl get nodes` — Ready; compose-стек работает как раньше (`curl -s localhost:18080/healthz`).

### Фаза 1 — ядро (собственный чарт, оркестратор остаётся на хосте)

- Создать `k8s/charts/homelab`: Redis, Qdrant, MQTT (PVC local-path), `media-api`, `system-api`, `web-ui`. Оркестратор (Hermes) остаётся на хосте.
- system-api в кластере ходит на: кластерный Redis, кластерный media-api, host Ollama (`host.k3s.internal:11434`), host mode executor (`:8092`), HA (опционально).
- web-ui в кластере: `/api/v1/chat` → Hermes (`host.k3s.internal:8642`), `/api/*` и `/docs` → system-api (кластер).
- Миграция env: `.env` → ConfigMap + Sealed Secrets.
- Запуск **параллельно** compose (NodePort на свободных портах), прогон health check и smoke: `/healthz`, режимы (`/v1/system/homelab-mode`), чат через Hermes (диалог, новости, погода — как в README).
- Переключение: compose down для перенесённых сервисов → порты отдаёт ingress/NodePort.
- **Критерий выхода**: голосовой контур работает на кластерной инфраструктуре (Hermes на хосте → кластерные Redis/Qdrant/MQTT, system-api, media-api); откат = `docker compose up -d` (манифесты compose не удаляем).

### Фаза 2 — опциональные профили на community-чартах

- По одному сервису на релиз, в порядке роста риска: SearxNG → qBittorrent → Nextcloud → Immich → Home Assistant → GitLab.
- Для каждого: `k8s/values/<service>.yaml`, миграция данных (PVC или hostPath по `docs/storage-raid.md`), проверка, выключение compose-профиля.
- **Критерий выхода**: соответствующий `--profile` больше не нужен; данные на месте.

### Фаза 3 — инфраструктура кластера

- Ingress (Traefik/Caddy) + единая схема портов/доменов; cert-manager при необходимости TLS (см. `docs/remote-access.md`).
- Sealed Secrets (kubeseal) — секреты в Git.
- **Критерий выхода**: все сервисы доступны через ingress; в Git нет открытых секретов.

### Фаза 4 — observability и эксплуатация

- `kube-prometheus-stack` в `monitoring` (заменяет compose-профиль `monitoring`), дашборды и алерты по образцу `docs/monitoring.md` + `docs/runbook-voice-monitoring.md`.
- Resources/limits для всех подов (приоритет — Ollama на хосте: кластеру оставляем headroom ≥8 GB RAM).
- `scripts/k8s-validate.sh` в CI: `helm lint`, `kubeconform`, `helm template` по всем чартам.
- **Критерий выхода**: метрики/алерты работают; CI зелёный.

### Фаза 5 — решение по host-сервисам и декомиссия compose

- **Решение принято:** Ollama/STT/TTS/wake word + Hermes + executors остаются на хосте — им нужны GPU (Radeon 890M), NPU (XDNA), аудиоустройства и прямой доступ к сессии/HDMI. Проброс в K8s (AMD device plugin, `/dev/kfd`/`/dev/dri`, аудио) усложняет отладку и не даёт выгоды на single-node. Задокументировано в §3.
- Профиль `voice` (speaker-recognition, speaker-personality-middleware) — часть голосового контура, остаётся в compose рядом с Hermes.
- Compose-манифесты помечаются legacy (шапка `docker-compose.yml`), но остаются как путь отката и reference.
- После ≥2 недель стабильной работы без откатов: заархивировать compose-профили, обновить README/`docs/architecture.md`.
- **Критерий выхода**: `docker-compose.yml` содержит только host-зависимые остатки (или помечен legacy); README/`docs/architecture.md` отражают K8s.

## 6. Риски и откат

| Риск | Митигация |
|---|---|
| Деградация голосового контура при миграции | Параллельный запуск (Фаза 1), откат = compose up |
| Зависимость кластера от хоста (Ollama/Hermes/executors) | `host.k3s.internal` + health-пробы system-api + мониторинг (фаза 4) |
| Потеря данных stateful-сервисов | Бэкап перед каждой фазой (`scripts/backup.sh`); PVC с retain |
| GPU/аудио в K8s | Host-сервисы (включая Hermes) не переносим до отдельного решения (Фаза 5) |
| Рост сложности для одного узла | Фазы независимы; любую можно не делать — compose остаётся рабочим |
| Конфликт портов 18080/8090 при параллельном запуске | NodePort на других портах до переключения |

## 7. Definition of Done (весь план)

- Все контейнерные сервисы управляются Helm-релизами, конфигурация — в Git.
- Оркестратор — Hermes на хосте; system-api, media-api, web-ui — в кластере.
- `curl -s localhost:18080/healthz` отвечает от system-api в кластере; голосовые сценарии (диалог, погода, медиа, умный дом) работают через Hermes.
- Секреты — только Sealed Secrets/`.env`; в Git открытых секретов нет.
- CI валидирует чарты (`k8s-validate.sh`); документация (`k8s/README.md`, `docs/architecture.md`) актуальна.
