# NN4K 1.5.6 — Windows

- Fixed YouTube in-app WebView on Windows:
  - Added `webview_flutter_windows` dependency (v1.3.2) for WebView2/Edge support
  - Added `webview_flutter_windows_plugin.dll` and `WebView2Loader.dll` to build installer whitelist
- Theme customization fixes (from 1.5.5):
  - ThemeModeSelector: dropdown (PortSelect) instead of buttons
  - Custom themes appear alongside system/light/dark
  - CustomThemeManager saves actual PortColors values (not hardcoded gray)
  - Light theme enabled (was hardcoded to dark)
  - Theme UI moved out of customImage section to personalization
  - Custom theme names persisted on save/delete
  - "Apply theme" sets customThemePath to trigger loading
- All features from 1.5.4 included