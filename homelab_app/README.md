# homelab_app

Кроссплатформенный Flutter-клиент Homelab: чат через **Hermes** (OpenAI-совместимый API-сервер), дашборд и режимы через **system-api**. Один код — Android, iOS, Windows, macOS, Linux.

## Первый запуск

При первом запуске откроется экран **настройки сервера**: введи IP (или домен) и порт. Рекомендуется подключаться через веб-прокси (порт `18079`) с включённой опцией «Через веб-интерфейс» — тогда и чат (→ Hermes `:8642`), и системные эндпоинты (→ system-api `:18080`) идут через один origin.

Адрес сохраняется локально (SharedPreferences) и используется для всех запросов.

## Запуск и сборка

```bash
# Зависимости
flutter pub get

# Запуск (выбери устройство/эмулятор)
flutter run

# Сборка под платформу
flutter build apk          # Android
flutter build ios          # iOS (на macOS)
flutter build windows      # Windows
flutter build macos        # macOS
flutter build linux        # Linux
```

## Структура

- `lib/screens/server_config_screen.dart` — экран ввода IP:порт, сохранение в SharedPreferences.
- `lib/screens/home_screen.dart` — главный экран (чат + дашборд).
- `lib/src/settings/settings_service.dart` — чтение/запись базового URL сервера.
- `lib/src/api/homelab_api.dart` — клиент API: `chat`/`chatStream` (Hermes), `getSystemStatus`/`probeServices` (system-api).
