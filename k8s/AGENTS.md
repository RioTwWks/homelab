# Kubernetes (K3s)

Миграция с Docker Compose на K3s + Helm. **Источник правды по фазам 0–2 — `k8s/README.md`**:
порядок установки, smoke-пробы, переключение портов, откат. Здесь — только инварианты.

## Структура

```
k8s/
  charts/homelab/    # собственный чарт ядра (values.yaml — все ручки)
  namespaces/        # namespace-манифесты
  values/            # values для community-чартов
scripts/
  k8s-install.sh     # установка K3s + helm на хост (НЕ запускать автономно)
  k8s-validate.sh    # helm lint + kubeconform + helm template
```

## Правила (критично)

- Секреты — только `.env` / Sealed Secrets (фаза 3). В `values.yaml` секретов нет.
- Stateful-сервисы — PVC на `local-path`; **бэкап (`scripts/backup.sh`) перед каждой фазой**.
- Compose-манифесты не удалять до фазы 5 — это путь отката.
- `kubectl apply/delete` и `scripts/k8s-install.sh` — заблокированы на уровне `opencode.jsonc`.
- Валидация чартов: `scripts/k8s-validate.sh` (нужны helm и kubeconform в PATH).
