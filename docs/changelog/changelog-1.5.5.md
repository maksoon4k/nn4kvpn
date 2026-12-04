# NN4K 1.5.5 — Windows

- Theme customization fixes:
  - ThemeModeSelector: now uses dropdown (PortSelect) instead of buttons
  - Custom themes appear in dropdown alongside system/light/dark
  - CustomThemeManager saves actual PortColors values (not hardcoded gray)
  - CustomThemeManager updates customThemeNames when saving/deleting themes
  - CustomThemeManager applies theme by setting customThemePath
  - Light theme enabled in main.dart (was hardcoded to dark)
  - Theme customization UI moved out of customImage section to personalization
  - Added customThemeTokensProvider for future reactive theme loading
- All features from 1.5.4 included