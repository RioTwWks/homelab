# Ansible — provisioning хоста homelab

## Структура

| Путь | Назначение |
|------|------------|
| `playbooks/site.yml` | Основной playbook |
| `playbooks/voice.yml` | Голосовой контур |
| `playbooks/remote_access.yml` | AmneziaWG / Headscale / Cloudflare |
| `roles/common` | Базовые пакеты и настройки |
| `roles/homelab_compose` | Docker Compose-стек |
| `roles/ollama` | Ollama на хосте |
| `roles/remote_access` | Удалённый доступ |
| `roles/systemd` | systemd units |
| `roles/voice` | Голос (Whisper/TTS) |
| `group_vars/all.yml` | Общие переменные |
| `group_vars/local.yml.example` | Шаблон локальных (секретных) переменных |

## Конвенции

- `ansible.cfg`: inventory `inventory/hosts.yml`, `roles_path = roles`, `become: sudo`.
- **Секреты — только в `group_vars/local.yml`** (gitignored). Редактировать — только
  `local.yml.example`; реальные значения держать вне git.
- `ansible-playbook` **не запускать автономно** — только руками с явным подтверждением
  (защищено на уровне `opencode.jsonc`). Для валидации — `ansible-playbook --syntax-check`.
- Документация: `docs/remote-access.md`, `docs/k8s-helm-plan.md`.
