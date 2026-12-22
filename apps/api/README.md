# MOSTVPN API

Сервис управляет аккаунтами, сроком подписки, устройствами и персональными конфигурациями серверов. Он **не разворачивает Xray, не создаёт пользователей на VPN-сервере и не устанавливает туннель на устройстве**. Администратор отдельно создаёт конфигурацию на своём сервере, затем добавляет её в API конкретному пользователю.

## Запуск

1. Скопируйте корневой `.env.example` в `.env`. Создайте случайные `POSTGRES_PASSWORD` и `JWT_SECRET`; для `CONFIG_ENCRYPTION_KEY` используйте `python -c "from cryptography.fernet import Fernet; print(Fernet.generate_key().decode())"`. Секреты нельзя коммитить.
2. В корне репозитория выполните `docker compose up --build -d`. API слушает только `127.0.0.1:8000`; для внешнего доступа нужен HTTPS reverse proxy.
3. Один раз выполните `docker compose exec api python -m mostvpn_api.admin` для создания администратора из `ADMIN_EMAIL` и `ADMIN_PASSWORD`. Уберите `ADMIN_PASSWORD` из окружения контейнера после создания аккаунта и пересоздайте контейнер.
4. Для тестов: `cd apps/api && python -m pip install -r requirements-dev.txt && python -m pytest -q`.

Для локального запуска без Docker установите зависимости, заполните `JWT_SECRET`, `CONFIG_ENCRYPTION_KEY`, `DATABASE_URL` и выполните `uvicorn mostvpn_api.server:app --host 127.0.0.1 --port 8000 --no-access-log` из `apps/api`.

## Работа API

| Действие | Метод и путь | Доступ |
| --- | --- | --- |
| Проверка процесса | `GET /healthz` | Публичный |
| Регистрация / вход | `POST /v1/auth/register`, `POST /v1/auth/login` | Публичный |
| Профиль / локации | `GET /v1/me`, `GET /v1/locations` | Bearer JWT |
| Персональные конфигурации | `GET /v1/configs` | Активная подписка |
| Список / добавление / удаление устройств | `GET, POST /v1/devices`, `DELETE /v1/devices/{id}` | Пользователь |
| Новый URL подписки | `POST /v1/subscription/token` | Активная подписка |
| Экспорт для VPN-клиента | `GET /v1/subscription/{token}` | Секретный URL |
| Пользователи, срок и отключение доступа | `GET /v1/admin/users`, `POST /v1/admin/users/{id}/grant`, `POST /v1/admin/users/{id}/disable` | Администратор |
| Серверы и их доступность | `GET, POST /v1/admin/nodes`, `PATCH /v1/admin/nodes/{id}` | Администратор |
| Привязка / удаление персонального ключа | `POST /v1/admin/credentials`, `DELETE /v1/admin/credentials/{node_id}/{user_id}` | Администратор |

Образец входа: `{"email":"user@example.com","password":"unique-long-password"}`; в остальных пользовательских запросах передавайте `Authorization: Bearer <access_token>`. Администратор задаёт подписку через `{"days":30,"max_devices":2}`. Сервер создаётся с `name`, `country` (код из двух заглавных букв), `city`, `protocol`, `priority`; затем оператор отмечает его доступным через `{"enabled":true,"healthy":true}` и привязывает **индивидуальный уже действующий** ключ запросом `{"user_id":1,"node_id":1,"uri":"vless://..."}`. При одинаковом приоритете порядок определяется ID. В публичных локациях секретов нет.

## Ограничения перед запуском коммерческого VPN

- Состояние `healthy` задаётся оператором вручную и означает лишь его отметку. Нужны реальные проверки на целевых сетях: туннель, DNS, повторные подключения и переключение на клиенте. Сервер не выполняет автоматическое переключение за клиента.
- Лимит устройств ограничивает регистрацию в API. Для реального лимита подключений необходим учёт и отзыв ключей непосредственно в VPN-движке. Владелец URL подписки может скопировать его; при утечке немедленно выпустите новый URL. Выход из JWT не отзывает уже выданный URL.
- URL подписки содержит секрет: отключите журналирование полного пути на reverse proxy. Используйте HTTPS, лимиты запросов на регистрацию/вход/URL подписки, резервные копии базы, управление ключами шифрования и миграции схемы. `create_all` создаёт начальную схему, но не выполняет миграции при изменениях модели.
- Доступ через Telegram, автоматический биллинг, интеграция платёжного провайдера и развёртывание VPN-узлов сюда не входят. Нельзя считать поле `subscription_active` подтверждением оплаты: только администратор вручную выдаёт срок.


## Namecheap Linux VPS

The supported installer target is Ubuntu 24.04 LTS on amd64 or arm64. From a fresh VPS, install Git, clone this repository, then run:

    sudo bash deploy/install-namecheap-ubuntu2404.sh

The installer installs Docker Engine and the Compose plugin, verifies Docker, creates a private root-level .env only when one does not exist, and registers the mostvpn-compose systemd unit. It does not overwrite an existing .env or delete the PostgreSQL pgdata volume. The API is bound to 127.0.0.1:8000; configure HTTPS reverse proxy before public access. It does not install Xray/AmneziaWG or provision VPN users.

Before updates, create a PostgreSQL backup:

    umask 077
    mkdir -p backups
    docker compose exec -T db pg_dump -U mostvpn -d mostvpn -Fc > backups/mostvpn-$(date -u +%Y%m%dT%H%M%SZ).dump

For restore, stop API writes, preserve the current database separately, and restore only a verified dump. pg_restore with --clean replaces existing database objects; do not run it casually. Keep backups off the VPS and test restores on a separate database.

## Verified implementation scope and limitations

- The API is currently a small FastAPI control-plane monolith. HTTP routes in mostvpn_api/app.py directly use SQLAlchemy sessions and ORM models. Feature-based presentation/application/domain/infrastructure layers and repository ports are not yet implemented.
- SQLAlchemy create_all creates missing tables but does not migrate existing schemas. Alembic migrations are not present. Back up existing databases before schema changes; create_all is not a migration system.
- SQLite connections now enable PRAGMA foreign_keys=ON so declared ON DELETE CASCADE constraints are enforced. PostgreSQL remains recommended for VPS deployments.
- Node healthy status is manually set by an operator, not checked by a worker. Device limits currently constrain API fingerprints only; they do not enforce one physical device or limit active VPN tunnels.
- Telegram bot/admin API, payment providers, verified payment webhooks, encrypted billing credential management, node-agent, automatic Xray/AmneziaWG provisioning and revocation, and relay mode are not implemented. Subscription periods are granted manually by an administrator.
- The Namecheap installer deploys only the API and PostgreSQL via Docker Compose. Python API does not carry VPN traffic.
