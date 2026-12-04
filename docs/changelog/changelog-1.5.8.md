# NN4K 1.5.8 — Windows

Критические исправления тем, YouTube и матрицы:

- **Темы:**
  - Исправлен селектор темы: подпись больше не ломается по буквам в столбец, выпадающий список отображается корректно (убрана обёртка _SettingRow вокруг ThemeModeSelector)
  - Исправлено применение цветов: accentColorProvider теперь реально управляет PortColors.accent/accentForeground через setAccentColors()
  - Исправлено сохранение настроек темы: accentPreset, customAccentColor, customThemePath теперь записываются в toJson() (раньше терялись при перезапуске)
  - Кастомные темы загружаются при старте через customThemeTokensProvider
- **YouTube:**
  - Переписан на корректный Windows API (`webview_flutter_windows`: WebviewController/Webview) — старый `webview_flutter` не имеет Windows-реализации, поэтому WebView был пустым
  - Удалён неработающий `webview_flutter`
  - На не-Windows платформах ссылка открывается во внешнем браузере
- **Матрица:**
  - Исправлен выход: CustomPaint больше не получает бесконечную высоту внутри SingleChildScrollView (фиксированная высота 300), кнопка закрытия работает
- Добавлены тесты на селектор темы и сохранение настроек
