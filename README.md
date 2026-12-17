# Messenger MVP

Рабочий MVP мессенджера для Android/iOS: клиент .NET MAUI, API ASP.NET Core, PostgreSQL, MinIO и SignalR. Светлая верстка основных экранов основана на макете Figma: авторизация, чаты и папки, переписка, контакты, настройки и музыка с мини-плеером.

## Демонстрация и дизайн

- [Скачать APK для Android](https://github.com/holo2k/MessengerMAUI/releases/latest)
- [Swagger учебного API](https://api.projectdomain.ru/swagger/index.html)
- [Паспорт проекта](https://disk.yandex.ru/i/PHAA0XDLpysrQA)
- [Интерактивный макет в Figma](https://www.figma.com/proto/58XBLhGjbxnSeOwZFHOrBX/%D0%9C%D0%B0%D0%BA%D0%B5%D1%82-%D0%BC%D0%B5%D1%81%D1%81%D0%B5%D0%BD%D0%B4%D0%B6%D0%B5%D1%80%D0%B0?node-id=0-8102&t=qTVLZn6lLxKEsrzr-1)

### Вход в готовый демоаккаунт

1. Установите APK из релиза и откройте **Messenger Demo**. Приложение уже подключено к учебному серверу.
2. На экране входа после `+7` введите `9000001001` и нажмите **Готово**.
3. Введите код `111111` и подтвердите вход. Номер полностью — `+7 900 000-10-01`. Аккаунт уже зарегистрирован, код в учебном режиме фиксирован.

Для собственного тестового аккаунта нажмите **Создать аккаунт** и используйте тот же код. При запуске с локальным API сначала зарегистрируйтесь в своей базе.

### Проверка переписки с демоботом

На учебном сервере откройте **Контакты**, найдите **Демо Бот** по номеру **+7 900 000-10-02** или по имени пользователя `messenger_demo_bot` и добавьте его в контакты. Откройте переписку и отправьте текстовое сообщение. Бот ответит «Привет! Я демобот. Твоё сообщение получено.»

## Что реализовано

- регистрация и вход по российскому номеру; в Development SMS-код фиксирован: `111111`;
- JWT access token, ротация refresh token, отзыв сессий и защита от повторного использования;
- профиль, username, био, аватар, приватность, смена номера и email 2FA;
- контакты, прямые и групповые чаты, роли, архив, прочтение, mute и папки с изменяемым порядком;
- шифрование текста сообщений на сервере, поиск, редактирование, удаление, закрепление и SignalR-синхронизация;
- приватные загрузки MinIO, фото/видео/файлы/аудиосообщения;
- музыкальная библиотека, загрузка треков и обложек, отправка песен в чаты, модерация, streaming/download и локальный MAUI-плеер;
- поддержка и отложенное на 30 дней удаление аккаунта.

## Локальный запуск на Windows

Для API понадобятся .NET SDK 10.0.401, Docker Desktop и `dotnet-ef` 10.0.12. Если `dotnet ef --version` не находит инструмент, установите его командой `dotnet tool install --global dotnet-ef --version 10.0.12`. Для Android-клиента дополнительно понадобятся workload MAUI/Android, Android SDK с настроенным эмулятором и JDK 21.

1. Запустите Docker Desktop. В PowerShell из корня проекта выполните `./scripts/prepare-dev.ps1`. Скрипт запустит PostgreSQL и MinIO, дождётся их готовности и применит миграции. Последняя строка при успехе — `Development dependencies and database are ready.`.
2. Запустите `./scripts/run-api.ps1` из корня проекта. Когда появится строка `Now listening on: http://localhost:5192`, откройте [Swagger](http://localhost:5192/swagger/) или проверьте [состояние API](http://localhost:5192/health). Оставьте окно открытым. Чтобы остановить API, нажмите `Ctrl+C`.
3. В другом окне PowerShell из корня проекта запустите Android-клиент с локальным API.

   ```powershell
   $env:MESSENGER_API_BASE_URL = 'http://10.0.2.2:5192/'
   ./scripts/run-android.ps1
   ```

   Скрипт запустит настроенный эмулятор и установит Debug-сборку. Параметр `-AvdName` позволяет выбрать эмулятор по имени. В Development для входа по номеру используйте SMS-код `111111`.

В корневом `.env` уже есть публичные настройки для локального запуска. Для своих значений, например для SMTP и проверки входа с двухфакторной аутентификацией по email, используйте игнорируемый Git файл `.env.local` в корне. Скрипты читают его после `.env`. Если вы уже запускали проект с собственным `.env`, сохраните его содержимое в `.env.local`, чтобы использовать прежние пароли контейнеров и ключи шифрования.

Первый локальный запуск может занять несколько минут из-за сборки образа MinIO. Если после обновления со старой версии MinIO пишет `Unable to write to the backend`, выполните `docker compose run --rm --no-deps --user 0:0 --entrypoint chown minio -R 1000:1000 /data`, затем снова запустите `./scripts/prepare-dev.ps1`. Эта команда меняет владельца файлов в существующем томе MinIO.

Без переопределения адреса MAUI-клиент подключается к общему Development API по `https://api.projectdomain.ru/`. HTTP по адресу `10.0.2.2` доступен в Debug на эмуляторе. Удалённый API и Release-клиент используют HTTPS.

Чтобы собрать APK из GitHub Releases самостоятельно, выполните `dotnet build src/Messenger.Maui/Messenger.Maui.csproj -f net10.0-android -c Debug -p:EmbedAssembliesIntoApk=true -p:ApplicationId=com.companyname.messenger.maui.teaching "-p:ApplicationTitle=Messenger Demo"`. Этот пакет устанавливается рядом с обычной сборкой Messenger.

Для сборки Android используйте путь без кириллицы. Если он содержит кириллицу, откройте проект через junction с путём из ASCII-символов.

```powershell
New-Item -ItemType Junction -Path "$env:LOCALAPPDATA\MessengerWorkspace" -Target (Get-Location)
Set-Location "$env:LOCALAPPDATA\MessengerWorkspace"
```

## Проверка

Из PowerShell выполните `./scripts/verify.ps1`. Скрипт проверяет форматирование, restore, все тесты, API, Android, миграции, здоровье Compose и возможные секреты. iOS собирается только на macOS — см. [docs/IOS-BUILD.md](docs/IOS-BUILD.md).

Подробности: [API](docs/API.md), [безопасность](docs/SECURITY.md), [музыка и права](docs/MUSIC-COPYRIGHT.md).

## Развёртывание API в Docker на Ubuntu

Установите Docker и плагин Docker Compose. Направьте A-записи `projectdomain.ru` и `api.projectdomain.ru` на сервер и откройте входящие порты 80 и 443. Caddy получает и продлевает TLS-сертификаты автоматически. Выполните в каталоге `deploy/docker`.

```sh
bash init-env.sh
docker compose --env-file .env.server build api minio
docker compose --env-file .env.server up -d
curl -fsS https://api.projectdomain.ru/health
```

Скрипт создаёт закрытый `.env.server` и сохраняет его при повторных запусках. Для email 2FA добавьте в него параметры `Smtp__Host`, `Smtp__Port`, `Smtp__Username`, `Smtp__Password` и `Smtp__FromAddress`. Контейнер `migrate` применяет миграции перед запуском API. Том PostgreSQL хранит данные, том MinIO хранит файлы. Caddy также публикует API «Домашней кухни» по адресу `https://projectdomain.ru/kitchen/`, когда этот проект запущен на том же сервере.

GitHub Actions проверяет изменения при push и pull request. Прежнее развёртывание через systemd осталось отдельным ручным workflow `Deploy Development (legacy systemd)`.
