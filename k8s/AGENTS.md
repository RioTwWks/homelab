# Kubernetes (K3s)

Миграция с Docker Compose на K3s + Helm. **Источник правды по всем фазам —
`k8s/README.md`**: порядок установки, smoke-пробы, переключение портов, откат.
Здесь — только инварианты.

## Структура

```
k8s/
  charts/homelab/    # собственный чарт ядра: redis, qdrant, mqtt, media-api, system-api, web-ui, ingress
  namespaces/        # namespace-манифесты (homelab, infra, monitoring + community-сервисы)
  values/            # values для community-чартов и инфраструктуры:
                     #   ingress/{traefik,caddy,ingress-nginx}.yaml, cert-manager, sealed-secrets, kube-prometheus-stack
  manifests/         # ручные ресурсы: PVC (immich), issuers cert-manager, дашборд Grafana, PrometheusRule
scripts/
  k8s-install.sh     # установка K3s + helm на хост (НЕ запускать автономно)
  k8s-validate.sh    # helm lint + kubeconform + helm template
  k8s-seal.sh        # .env / KEY=VALUE → SealedSecret (kubeseal)
```

## Правила (критично)

- Секреты — только `.env` / Sealed Secrets (фаза 3). В `values.yaml` секретов нет.
- Stateful-сервисы — PVC на `local-path`; **бэкап (`scripts/backup.sh`) перед каждой фазой**.
- Compose-манифесты не удалять до конца фазы 5 — это путь отката.
- `kubectl apply/delete` и `scripts/k8s-install.sh` — заблокированы на уровне `opencode.jsonc`.
- Валидация чартов: `scripts/k8s-validate.sh` (нужны helm и kubeconform в PATH).
