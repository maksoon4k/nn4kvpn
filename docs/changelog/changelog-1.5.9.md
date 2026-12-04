# NN4K 1.5.9 — Windows

Крупное обновление функциональности:

## Редактирование роутинг-профиля
- В диалоге пресетов роутинга добавлено редактирование правил «на месте» (карандаш у правила → загрузить в форму → Сохранить)
- Добавлен редактор сырого JSON пресета (кнопка «Редактировать JSON»): name / defaultOutboundTag / rules — с валидацией
- Исправлено: правки правил активного пресета теперь вызывают переподключение (раньше слушали только смену id)

## Новые протоколы (xray-core)
- **VMess** (base64 JSON и `vmess://uuid@host`, TCP/WS/gRPC/H2, TLS, alterId, security) — парсер + конфиг + маппер
- **Trojan** (`trojan://password@host`, TCP/WS/gRPC, TLS/SNI/fingerprint) — парсер + конфиг + маппер
- **Shadowsocks** (`ss://` SIP002 и legacy base64) — парсер + конфиг + маппер
- **VLESS WebSocket** (`type=ws`) — добавлен в модель, парсеры и xray streamSettings
- Поддержка новых протоколов в xray-json подписках и base64-подписках
- Ctrl+V и диплинк распознают `vmess://`, `trojan://`, `ss://`
- Убраны «неправильные» исключения при парсинге битых ss-ссылок в подписках (теперь попадают в skipped)

## VLESS вручную и папки
- Кнопка «VLESS вручную» в диалоге добавления сервера: адрес/порт/UUID/имя/транспорт/безопасность/SNI/Reality-key/path — без необходимости собирать ссылку
- Кнопка «Новая папка» в списке серверов — создаёт пользовательскую группу в standalone-списке
- `CoreConfigController`: `addStandaloneGroup`, `renameGroup`, `removeGroup`, `addServerToGroup`
- `ServerGroup.copyWith` — для редактирования групп
- Исправлено: перетаскивание сервера в standalone-папку больше не no-op (`moveNode` теперь понимает id standalone-групп)
-_recursive helpers для rename/remove/move в дереве_

## Тесты
- `popular_protocols_test.dart` — парсеры VMess/Trojan/SS, JSON round-trip, xray outbound mapping, VLESS WS
- `group_management_test.dart` — copyWith и сериализация групп
- Все существующие тесты зелёные (кроме старого флейкового pingTcp)
