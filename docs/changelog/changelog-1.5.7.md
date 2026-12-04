# NN4K 1.5.7 — Windows

- Theme customization fixes:
  - ThemeModeSelector: fixed dropdown using String values ('system'/'light'/'dark'/'custom:<name>') instead of duplicate AppThemeMode.dark values
  - PortColors: added _customTokens map and _getToken() to override defaults with custom theme colors
  - PortColors: added setCustomTokens() and notifyThemeChanged() for reactive updates
  - CustomThemeManager._applyTheme(): now loads tokens into PortColors and triggers rebuild
  - main.dart: watches customThemeTokensProvider and applies tokens on load
  - main.dart: triggers custom theme loading at startup if path is set
- YouTube in-app WebView fix (WebView2/Edge via webview_flutter_windows)
- All features from 1.5.6 included