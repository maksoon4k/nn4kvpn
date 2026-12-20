import 'dart:convert';

import 'hysteria2_link_parser.dart';
import 'import_result.dart';
import 'popular_protocol_parsers.dart';
import 'vless_link_parser.dart';

/// Parses plain-text or base64-wrapped proxy links. Malformed lines are
/// isolated and diagnostics omit the original link and its credentials.
SubscriptionImportResult parseBase64Subscription(String body) {
  final decoded = _decodeBody(body);
  final servers = <ImportedServer>[];
  final skipped = <ImportSkipped>[];
  for (final rawLine in const LineSplitter().convert(decoded)) {
    final line = rawLine.trim();
    if (line.isEmpty || line.startsWith('#')) continue;
    final separator = line.indexOf('://');
    final candidate = separator > 0 && separator < 32
        ? line.substring(0, separator).toLowerCase()
        : '';
    final scheme = _schemePattern.hasMatch(candidate) ? candidate : 'link';
    final normalized = separator > 0 && scheme != 'link'
        ? '$scheme${line.substring(separator)}'
        : line;
    try {
      if (scheme == 'vless') {
        final parsed = parseVlessLink(normalized);
        servers.add(ImportedServer(name: parsed.name, config: parsed.config));
      } else if (scheme == 'hysteria2' || scheme == 'hy2') {
        final parsed = parseHysteria2Link(normalized);
        servers.add(ImportedServer(name: parsed.name, config: parsed.config));
      } else {
        final parsed = tryParsePopularLink(normalized);
        if (parsed == null) {
          skipped.add(
            ImportSkipped(
              label: scheme,
              reason: 'Протокол $scheme пока не поддерживается',
            ),
          );
        } else {
          servers.add(ImportedServer(name: parsed.name, config: parsed.config));
        }
      }
    } on VlessLinkFormatException catch (e) {
      skipped.add(ImportSkipped(label: scheme, reason: e.message));
    } on Hysteria2LinkFormatException catch (e) {
      skipped.add(ImportSkipped(label: scheme, reason: e.message));
    } on PopularLinkFormatException catch (e) {
      skipped.add(ImportSkipped(label: scheme, reason: e.message));
    } on FormatException {
      skipped.add(
        ImportSkipped(label: scheme, reason: 'Неверный формат ссылки'),
      );
    } on ArgumentError {
      skipped.add(
        ImportSkipped(label: scheme, reason: 'Неверный формат ссылки'),
      );
    } on TypeError {
      skipped.add(
        ImportSkipped(label: scheme, reason: 'Неверные параметры ссылки'),
      );
    }
  }
  return SubscriptionImportResult(servers: servers, skipped: skipped);
}

final _schemePattern = RegExp(r'^[a-z][a-z0-9+.-]*$');
final _whitespace = RegExp(r'\s+');

String _decodeBody(String body) {
  final trimmed = body.trim();
  if (trimmed.contains('://')) return trimmed;
  try {
    return utf8.decode(
      base64.decode(base64.normalize(trimmed.replaceAll(_whitespace, ''))),
    );
  } on FormatException {
    return trimmed;
  }
}
