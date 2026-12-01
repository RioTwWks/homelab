# Статический UI для K8s-образа homelab/web-ui (nginx conf монтируется из ConfigMap чарта).
# Сборка из корня репозитория: docker build -t homelab/web-ui:latest -f web_ui/Dockerfile .
# Compose-профиль `ui` этот образ не использует — там nginx:alpine + bind-mount (см. docker-compose.yml).
FROM nginx:alpine
COPY web_ui/ /usr/share/nginx/html/
