import 'package:flutter/material.dart' show Icons, IconButton, CircularProgressIndicator;
import 'package:flutter/services.dart' show Clipboard, ClipboardData;
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../../../core_abstraction/app_settings_provider.dart';
import '../../../widgets/port_ui/port_ui.dart';

Uri youtubeAddress(String input) {
  final text = input.trim();
  if (text.isEmpty) return Uri.https('www.youtube.com', '/');
  if (text.length > 8192 || RegExp(r'[\x00-\x1f\\]').hasMatch(text)) {
    throw const FormatException('Слишком длинная или некорректная ссылка.');
  }
  final looksLikeUrl =
      RegExp(r'^[a-zA-Z][a-zA-Z0-9+.-]*:').hasMatch(text) ||
      RegExp(
        r'^(?:www\.|m\.|music\.)?youtube\.com(?:/|$)|^youtu\.be(?:/|$)',
        caseSensitive: false,
      ).hasMatch(text);
  if (!looksLikeUrl) {
    return Uri.https('www.youtube.com', '/results', {'search_query': text});
  }
  final uri = Uri.parse(text.contains('://') ? text : 'https://$text');
  final host = uri.host.toLowerCase();
  if (uri.scheme != 'https' ||
      uri.userInfo.isNotEmpty ||
      uri.port != 443 ||
      !(host == 'youtube.com' ||
          host.endsWith('.youtube.com') ||
          host == 'youtu.be')) {
    throw const FormatException(
      'Разрешены только HTTPS-ссылки youtube.com и youtu.be.',
    );
  }
  return uri;
}

class YoutubeTool extends ConsumerStatefulWidget {
  const YoutubeTool({super.key});
  @override
  ConsumerState<YoutubeTool> createState() => _YoutubeToolState();
}

class _YoutubeToolState extends ConsumerState<YoutubeTool> {
  final _input = TextEditingController();
  late final WebViewController _webViewController;
  bool _loading = true;
  String? _status;
  String _currentUrl = 'https://www.youtube.com/';

  @override
  void initState() {
    super.initState();
    final settings = ref.read(appSettingsProvider);
    final inApp = settings.youtubeInApp;

    _webViewController = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setNavigationDelegate(
        NavigationDelegate(
          onPageStarted: (url) {
            setState(() {
              _loading = true;
              _currentUrl = url;
            });
          },
          onPageFinished: (url) {
            setState(() {
              _loading = false;
              _currentUrl = url;
            });
          },
          onNavigationRequest: (request) {
            final uri = Uri.parse(request.url);
            if (uri.host.endsWith('youtube.com') || uri.host == 'youtu.be') {
              return NavigationDecision.navigate;
            }
            return NavigationDecision.prevent;
          },
        ),
      )
      ..loadRequest(Uri.parse(_currentUrl));
  }

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  Future<void> _open(String input) async {
    try {
      final uri = youtubeAddress(input);
      setState(() {
        _loading = true;
        _currentUrl = uri.toString();
      });
      await _webViewController.loadRequest(uri);
      if (!mounted) return;
      setState(() => _status = 'Загружено: ${uri.host}');
    } catch (error) {
      if (mounted) {
        setState(
          () => _status = error is FormatException
              ? error.message
              : 'Не удалось открыть: $error',
        );
      }
    }
  }

  Future<void> _goHome() async {
    await _webViewController.loadRequest(Uri.parse('https://www.youtube.com/'));
    if (!mounted) return;
    setState(() => _status = 'Главная YouTube');
  }

  Future<void> _copy() async {
    final url = _currentUrl;
    await Clipboard.setData(ClipboardData(text: url));
    if (mounted) setState(() => _status = 'Ссылка скопирована: $url');
  }

  Future<void> _reload() async {
    await _webViewController.reload();
    if (!mounted) return;
    setState(() => _status = 'Обновлено');
  }

  Future<void> _goBack() async {
    if (await _webViewController.canGoBack()) {
      await _webViewController.goBack();
    }
  }

  Future<void> _goForward() async {
    if (await _webViewController.canGoForward()) {
      await _webViewController.goForward();
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Row(
        children: [
          Expanded(
            child: Text('YouTube (встроенный)', style: PortText.p),
          ),
          IconButton(
            icon: const Icon(Icons.refresh, size: 18),
            onPressed: _reload,
            tooltip: 'Обновить',
          ),
          IconButton(
            icon: const Icon(Icons.arrow_back, size: 18),
            onPressed: _goBack,
            tooltip: 'Назад',
          ),
          IconButton(
            icon: const Icon(Icons.arrow_forward, size: 18),
            onPressed: _goForward,
            tooltip: 'Вперёд',
          ),
        ],
      ),
      const SizedBox(height: 8),
      Text(
        'Полноценный YouTube внутри приложения. Вход, подписки, история — всё работает.',
        style: PortText.muted,
      ),
      const SizedBox(height: 12),
      PortInput(
        key: const ValueKey('youtube-address'),
        controller: _input,
        placeholder: 'Поиск или ссылка на видео YouTube',
        onSubmitted: _open,
      ),
      const SizedBox(height: 10),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          PortButton(
            key: const ValueKey('youtube-open'),
            onPressed: _loading ? null : () => _open(_input.text),
            child: Text(_loading ? 'Загрузка…' : 'Открыть / Найти'),
          ),
          PortButton.outline(
            key: const ValueKey('youtube-home'),
            onPressed: _loading ? null : _goHome,
            child: const Text('Главная'),
          ),
          PortButton.outline(
            key: const ValueKey('youtube-copy'),
            onPressed: _copy,
            child: const Text('Скопировать URL'),
          ),
        ],
      ),
      const SizedBox(height: 12),
      Stack(
        children: [
          SizedBox(
            height: 400,
            child: WebViewWidget(controller: _webViewController),
          ),
          if (_loading)
            const Center(child: CircularProgressIndicator(strokeWidth: 2)),
        ],
      ),
      if (_status != null) ...[
        const SizedBox(height: 10),
        Text(_status!, style: PortText.small),
      ],
    ],
  );
}