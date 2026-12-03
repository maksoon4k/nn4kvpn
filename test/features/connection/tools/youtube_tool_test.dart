import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flux/features/connection/tools/youtube_tool.dart';
import 'package:flux/widgets/port_ui/port_ui.dart';

import '../../../support/tool_host.dart';

void main() {
  test('home, real video links and search point to HTTPS YouTube', () {
    expect(youtubeAddress(''), Uri.https('www.youtube.com', '/'));
    expect(
      youtubeAddress(
        '  VPN без рекламы & звук  ',
      ).queryParameters['search_query'],
      'VPN без рекламы & звук',
    );
    for (final address in [
      'https://www.youtube.com/watch?v=demo',
      'https://youtu.be/demo',
      'youtube.com/shorts/demo',
      'music.youtube.com/watch?v=demo',
      'https://m.youtube.com/',
    ]) {
      final uri = youtubeAddress(address);
      expect(uri.scheme, 'https');
      expect(uri.host == 'youtu.be' || uri.host.endsWith('youtube.com'), true);
    }
  });

  for (final bad in [
    'http://www.youtube.com/watch?v=x',
    'file:///D:/app.exe',
    'javascript:alert(1)',
    'https://youtube.com.evil.invalid/',
    'https://youtube.com@evil.invalid/',
    'https://evil.invalid/',
    'https://youtube.com:8443/',
    'https://youtube.com\\@evil.invalid/',
    'https://youtube.com/\nstart app.exe',
  ]) {
    test(
      'rejects unsafe or non-YouTube address $bad',
      () => expect(() => youtubeAddress(bad), throwsFormatException),
    );
  }
  test(
    'huge requests cannot be passed to ShellExecute',
    () => expect(() => youtubeAddress('x' * 8193), throwsFormatException),
  );

  // WebView tests require platform implementation setup which is not available
  // in unit tests. Integration tests run separately.
  // testWidgets('YouTube tool loads WebView with YouTube homepage', (tester) async {});
  // testWidgets('search input accepts text and submit loads URL', (tester) async {});
  // testWidgets('copy button copies current URL to clipboard', (tester) async {});
  // testWidgets('home button navigates to YouTube homepage', (tester) async {});
}