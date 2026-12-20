import 'flag_emoji.dart';

/// Автоопределение иконки сервера по названию — см. PLAN.md, "Иконки
/// серверов": удобная подсказка по умолчанию, пользователь сможет заменить
/// иконку вручную на любой эмодзи. Панели отдают remarks в одном из двух
/// видов:
/// - уже с флаг-эмодзи в начале ("🇩🇪 Basic - Germany 1", как у Happ);
/// - с двухбуквенным ISO-кодом строкой ("DE Basic - Germany 1").
/// Оба случая переносим в поле icon и убираем из отображаемого имени, чтобы
/// не дублировать.
final _flagEmojiPrefix = RegExp(
  r'^([\u{1F1E6}-\u{1F1FF}]{2})\s*(.+)$',
  unicode: true,
);
final _countryCodePrefix = RegExp(r'^([A-Za-z]{2})[\s\-_]+(.+)$');

({String? icon, String name}) deriveServerIcon(
  String rawName, {
  bool inferCountry = false,
}) {
  final trimmed = rawName.trim();

  final flagMatch = _flagEmojiPrefix.firstMatch(trimmed);
  if (flagMatch != null) {
    return (icon: flagMatch.group(1)!, name: flagMatch.group(2)!);
  }

  final codeMatch = _countryCodePrefix.firstMatch(trimmed);
  if (codeMatch != null) {
    final code = codeMatch.group(1)!.toUpperCase();
    if (_iso3166Alpha2.contains(code)) {
      return (icon: flagEmojiFromIsoCode(code), name: codeMatch.group(2)!);
    }
  }

  if (inferCountry) {
    final name = trimmed.replaceFirst(_countryDecoration, '').toLowerCase();
    final words = _countryPrefix.firstMatch(name)?.group(0);
    final country =
        _locationNames[words] ??
        _locationNames[_countryWord.firstMatch(name)?.group(0)];
    if (country != null) {
      return (icon: flagEmojiFromIsoCode(country), name: trimmed);
    }
  }

  return (icon: null, name: rawName);
}

final _countryDecoration = RegExp(r'^\P{L}+', unicode: true);
final _countryWord = RegExp(r'^\p{L}+', unicode: true);
final _countryPrefix = RegExp(r'^\p{L}+ +\p{L}+', unicode: true);
const _locationNames = {
  'hong kong': 'HK',
  'united kingdom': 'GB',
  'united states': 'US',
  'south korea': 'KR',
  'южная корея': 'KR',
  'англия': 'GB',
  'великобритания': 'GB',
  'лондон': 'GB',
  'england': 'GB',
  'uk': 'GB',
  'италия': 'IT',
  'italy': 'IT',
  'швейцария': 'CH',
  'switzerland': 'CH',
  'турция': 'TR',
  'turkey': 'TR',
  'türkiye': 'TR',
  'гонконг': 'HK',
  'германия': 'DE',
  'germany': 'DE',
  'финляндия': 'FI',
  'finland': 'FI',
  'польша': 'PL',
  'poland': 'PL',
  'нидерланды': 'NL',
  'netherlands': 'NL',
  'франция': 'FR',
  'france': 'FR',
  'сша': 'US',
  'usa': 'US',
  'япония': 'JP',
  'japan': 'JP',
  'сингапур': 'SG',
  'singapore': 'SG',
  'швеция': 'SE',
  'sweden': 'SE',
  'испания': 'ES',
  'spain': 'ES',
  'канада': 'CA',
  'canada': 'CA',
  'австрия': 'AT',
  'austria': 'AT',
};

const _iso3166Alpha2 = {
  'AD', 'AE', 'AF', 'AG', 'AI', 'AL', 'AM', 'AO', 'AQ', 'AR', 'AS', 'AT',
  'AU', 'AW', 'AX', 'AZ', 'BA', 'BB', 'BD', 'BE', 'BF', 'BG', 'BH', 'BI',
  'BJ', 'BL', 'BM', 'BN', 'BO', 'BQ', 'BR', 'BS', 'BT', 'BV', 'BW', 'BY',
  'BZ', 'CA', 'CC', 'CD', 'CF', 'CG', 'CH', 'CI', 'CK', 'CL', 'CM', 'CN',
  'CO', 'CR', 'CU', 'CV', 'CW', 'CX', 'CY', 'CZ', 'DE', 'DJ', 'DK', 'DM',
  'DO', 'DZ', 'EC', 'EE', 'EG', 'EH', 'ER', 'ES', 'ET', 'FI', 'FJ', 'FK',
  'FM', 'FO', 'FR', 'GA', 'GB', 'GD', 'GE', 'GF', 'GG', 'GH', 'GI', 'GL',
  'GM', 'GN', 'GP', 'GQ', 'GR', 'GS', 'GT', 'GU', 'GW', 'GY', 'HK', 'HM',
  'HN', 'HR', 'HT', 'HU', 'ID', 'IE', 'IL', 'IM', 'IN', 'IO', 'IQ', 'IR',
  'IS', 'IT', 'JE', 'JM', 'JO', 'JP', 'KE', 'KG', 'KH', 'KI', 'KM', 'KN',
  'KP', 'KR', 'KW', 'KY', 'KZ', 'LA', 'LB', 'LC', 'LI', 'LK', 'LR', 'LS',
  'LT', 'LU', 'LV', 'LY', 'MA', 'MC', 'MD', 'ME', 'MF', 'MG', 'MH', 'MK',
  'ML', 'MM', 'MN', 'MO', 'MP', 'MQ', 'MR', 'MS', 'MT', 'MU', 'MV', 'MW',
  'MX', 'MY', 'MZ', 'NA', 'NC', 'NE', 'NF', 'NG', 'NI', 'NL', 'NO', 'NP',
  'NR', 'NU', 'NZ', 'OM', 'PA', 'PE', 'PF', 'PG', 'PH', 'PK', 'PL', 'PM',
  'PN', 'PR', 'PS', 'PT', 'PW', 'PY', 'QA', 'RE', 'RO', 'RS', 'RU', 'RW',
  'SA', 'SB', 'SC', 'SD', 'SE', 'SG', 'SH', 'SI', 'SJ', 'SK', 'SL', 'SM',
  'SN', 'SO', 'SR', 'SS', 'ST', 'SV', 'SX', 'SY', 'SZ', 'TC', 'TD', 'TF',
  'TG', 'TH', 'TJ', 'TK', 'TL', 'TM', 'TN', 'TO', 'TR', 'TT', 'TV', 'TW',
  'TZ', 'UA', 'UG', 'UM', 'US', 'UY', 'UZ', 'VA', 'VC', 'VE', 'VG', 'VI',
  'VN', 'VU', 'WF', 'WS', 'YE', 'YT', 'ZA', 'ZM', 'ZW',
};
