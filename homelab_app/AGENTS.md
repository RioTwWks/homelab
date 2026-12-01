# homelab_app

Кроссплатформенный Flutter-клиент Homelab: чат через Hermes, дашборд через system-api.

## Команды

```bash
cd homelab_app
flutter pub get
flutter analyze
flutter test
flutter run -d linux   # или android, ios, windows, macos, web
```

## Структура

- `lib/screens/` — home, chat, dashboard, server_config
- `lib/src/api/homelab_api.dart` — HTTP: healthz, chat/chatStream (Hermes), system status/services
- `lib/src/settings/settings_service.dart` — URL сервера, тема (shared_preferences)
- `lib/widgets/` — chat UI components

## Подключение к серверу

Чат идёт в OpenAI-совместимый API-сервер Hermes (`:8642`), системные эндпоинты — в
system-api (`:18080`). Для единого origin подключайся через веб-прокси (`:18079` +
`useApiPrefix`).

## Сборка

```bash
flutter build apk
flutter build linux
flutter build windows
```

## Стиль

- Следовать `analysis_options.yaml` (`package:flutter_lints/flutter.yaml`) и `flutter_lints` ^6.
- Dart SDK `^3.11.0` (см. `pubspec.yaml`).
- HTTP через пакет `http`; stateful widgets для theme/settings (`shared_preferences`).

## Платформы

`android/`, `ios/`, `linux/`, `macos/`, `windows/`, `web/` — не ломать кроссплатформенность без необходимости.

## При изменении API

Обновить `homelab_api.dart` и модели в `lib/src/models/`. Синхронизировать с `web_ui/app.js` при необходимости.
