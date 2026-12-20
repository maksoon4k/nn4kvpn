<p align="center">
  <img src="docs/media/icon_with_black.png" width="84" alt="Логотип NN4K">
</p>
<h1 align="center">NN4K</h1>
<p align="center">Клиент для прокси и VPN с поддержкой подписок Xray</p>
<p align="center">
  <a href="https://github.com/maksoon4k/nn4kvpn/releases/latest"><b>Скачать для Windows</b></a>
  · <a href="https://github.com/maksoon4k/nn4kvpn/releases/tag/android-v1.6.7-test"><b>Скачать APK</b></a>
  · <a href="#возможности">Возможности</a>
  · <a href="#сборка-из-исходников">Сборка</a>
</p>

<p align="center">
  <img src="docs/media/xray-profiles.png" width="600" alt="Xray-подписка в NN4K. В списке видны названия серверов, флаги, протоколы и тип транспорта.">
</p>

<sub>Список Xray-профилей в NN4K 1.6.6. Для примера использованы тестовые имена серверов.</sub>

## Скачать

| Платформа | Что выбрать |
| --- | --- |
| **Windows x64** | `NN4KSetup-*.exe` для обычной установки или `*-windows-portable.zip`. В portable-версии распакуй всю папку и запусти `nn4k.exe`. [Релизы Windows](https://github.com/maksoon4k/nn4kvpn/releases/latest) |
| **Android 7.0+ · ARM64** | `*-android-arm64-test.apk` для ручной установки. Это тестовая сборка. Если старый APK подписан другим ключом, сохрани подписки и настройки перед его удалением. [Android 1.6.7](https://github.com/maksoon4k/nn4kvpn/releases/tag/android-v1.6.7-test) |

У Windows-установщика нет подписи Authenticode. SHA‑256 файлов есть в материалах релиза. Для запуска может понадобиться [Visual C++ Redistributable x64](https://learn.microsoft.com/en-us/cpp/windows/latest-supported-vc-redist), а для редакций Windows N/KN — Media Feature Pack. Готовых сборок для macOS, Linux, iOS и Windows ARM64 нет.

## Возможности

- **Подписки и отдельные серверы.** Добавляй ссылку через `+` или вставляй её из буфера. Поддерживаются обычные ссылки, списки ссылок в Base64, Xray JSON и [Magic JSON](docs/magic-json/magic_json.md).
- **Понятный список.** Подписки по умолчанию открываются списком. Показ папок можно включить рядом с поиском. Xray JSON сохраняет исходные названия, флаги и подписи вроде `VLESS / TCP / REALITY / JSON`. Поиск работает по названию, папке, подписке, адресу и протоколу. Кнопка пинга при активном поиске проверяет найденные серверы.
- **Обновление подписок.** Можно обновить одну подписку, все сразу или включить обновление выбранной подписки при запуске. Приложение сообщает, если часть профилей пропущена. Если старые названия были сокращены при группировке, обнови подписку, чтобы подхватить полные названия.
- **Задержка и автовыбор.** Проверяй отдельный сервер, папку или подписку. Результат привязан к измеренному варианту подключения. В группах с пунктом «Авто» клиент может выбрать сервер по свежему замеру.
- **Маршрутизация.** На Windows доступны системный прокси и TUN. Правила позволяют направлять домены, IP-адреса и приложения напрямую, через прокси или в блокировку. Для TUN нужны права администратора. На Android туннель работает через разрешение VPN в системе.
- **Обновления и оформление.** В Windows есть трей, автозапуск, темы и проверка новых версий в настройках. Автоустановка включается вручную. Интерфейс доступен на русском и английском.

<details>
<summary><b>Оформление и дополнительные инструменты</b></summary>

Можно менять акцент, стиль окна и иконок, выбрать фон с глобусом или подставить своё изображение. В разделе «Пинг» есть DNS-диагностика, которая запускается по запросу. В нижнем правом меню есть воксельная песочница, «Метеорный тир» с рогаткой и «Орбитальный курьер». Там же доступны калькулятор, фонарик, кассетный плеер и сапёр.

[Как работает DNS-диагностика](docs/DNS_DIAGNOSTICS.md)
</details>

**Протоколы** — VLESS (TCP, WebSocket, gRPC, XHTTP, TLS и Reality), Hysteria2, VMess, Trojan, Shadowsocks и SOCKS5. HTTP CONNECT импортируется из Xray JSON. Цепочки прокси и плагины Shadowsocks пока не поддерживаются.

## Первый запуск

1. Нажми `+` в списке серверов и вставь ссылку от своего сервиса или ссылку на отдельный сервер.
2. Выбери сервер. На Windows включи **Proxy** или **TUN**. На Android нажми **On** и подтверди системный запрос VPN.

NN4K использует твою подписку или настройки сервера. APK не содержит подписок с компьютера. Профиль Windows хранится в `%AppData%\flux`.

## Сборка из исходников

Нужен **Flutter 3.50.1**. Версии ядер и контрольные суммы хранятся в [`scripts/core_versions.env`](scripts/core_versions.env).

<details>
<summary><b>Windows x64</b></summary>

Нужны Visual Studio с C++, Windows SDK x64 и Inno Setup 7.1.1 для упаковки.

```powershell
flutter pub get --enforce-lockfile
flutter analyze --no-pub --no-fatal-infos
flutter test --no-pub
./scripts/build_installer.ps1 -UpdateRepository maksoon4k/nn4kvpn -IsccPath 'C:\path\to\ISCC.exe'
```

[Настройка SDK, артефакты и проверки](docs/WINDOWS_BUILD.md)
</details>

<details>
<summary><b>Android ARM64</b></summary>

Нужны JDK 21, Android SDK 36, NDK `28.2.13676358` и Go 1.27. Сначала собери `libv2ray.aar` по инструкции для [Android-ядра](android/app/libs/SOURCE.md).

```bash
flutter pub get --enforce-lockfile
flutter build apk --release --target-platform android-arm64 --split-per-abi --no-pub
```

APK появится в `build/app/outputs/flutter-apk/`. Для тестовых релизов используется [Android CI](.github/workflows/android-test-release.yml).
</details>

## Документация

[Windows-обновления](docs/WINDOWS_UPDATES.md) · [DNS-диагностика](docs/DNS_DIAGNOSTICS.md) · [Проверка безопасности](docs/SECURITY_AUDIT.md) · [История версий](docs/changelog/) · [Сторонние компоненты и лицензии](THIRD_PARTY_NOTICES.md)

NN4K основан на Flux. Основное ядро — Xray, на Windows в режиме TUN также используется мост sing-box. [Flux](https://github.com/fllcker/flux-vpn-client) · [Xray-core](https://github.com/XTLS/Xray-core) · [sing-box](https://github.com/SagerNet/sing-box)
