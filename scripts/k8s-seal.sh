#!/usr/bin/env bash
# Запечатать секрет (SealedSecret) для коммита в Git — план docs/k8s-helm-plan.md, фаза 3.
# Требует: kubectl, kubeseal, доступ к кластеру + установленный sealed-secrets.
#
# Использование:
#   scripts/k8s-seal.sh <namespace> <secret-name> KEY=VALUE [KEY=VALUE ...]
#   scripts/k8s-seal.sh <namespace> <secret-name> --from-env-file .env
#
# Результат: <secret-name>.sealed.yaml — шифрованный, можно коммитить.
# Открытый .env / plain Secret в Git НЕ хранить.
set -euo pipefail

NS="${1:?usage: k8s-seal.sh <namespace> <secret-name> KEY=VALUE... | --from-env-file FILE}"
NAME="${2:?usage: k8s-seal.sh <namespace> <secret-name> KEY=VALUE... | --from-env-file FILE}"
shift 2

FROM_ARGS=()
if [[ "${1:-}" == "--from-env-file" ]]; then
  ENVFILE="${2:?--from-env-file требует путь к файлу}"
  FROM_ARGS+=("--from-env-file=${ENVFILE}")
else
  for kv in "$@"; do
    FROM_ARGS+=("--from-literal=${kv}")
  done
fi

# Scope strict (запечатан под конкретный namespace+name) — надёжнее для Git.
kubectl create secret generic "$NAME" -n "$NS" \
  "${FROM_ARGS[@]}" \
  --dry-run=client -o yaml |
  kubeseal \
    --controller-name sealed-secrets \
    --controller-namespace kube-system \
    --format yaml > "${NAME}.sealed.yaml"

echo "OK: ${NAME}.sealed.yaml (namespace=${NS}) — можно коммитить в Git."
