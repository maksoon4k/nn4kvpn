import 'dart:io';

import 'package:flutter/material.dart' show Icons, IconButton, CircularProgressIndicator;
import 'package:flutter/services.dart' show Clipboard, ClipboardData;
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:webview_flutter_windows/webview_flutter_windows.dart';

import '../../../app/external_web.dart';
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

/// YouTube внутри приложения. На Windows используется WebView2 (Edge) через
/// `webview_flutter_windows` — это единственный пакет с реализацией для
/// Windows. `webview_flutter` работает только на Android/iOS, поэтому на
/// остальных платформах ссылка открывается во внешнем браузере.
class YoutubeTool extends ConsumerStatefulWidget {
  const YoutubeTool({super.key});
  @override
  ConsumerState<YoutubeTool> createState() => _YoutubeToolState();
}

class _YoutubeToolState extends ConsumerState<YoutubeTool> {
  final _input = TextEditingController();
  WebviewController? _controller;
  bool _loading = true;
  bool _canGoBack = false;
  bool _canGoForward = false;
  String? _status;
  String _currentUrl = 'https://www.youtube.com/';

  @override
  void initState() {
    super.initState();
    if (Platform.isWindows) {
      _initWebView();
    } else {
      setState(() {
        _loading = false;
        _status = 'На этой платформе YouTube открывается во внешнем браузере.';
      });
    }
  }

  Future<void> _initWebView() async {
    try {
      final version = await WebviewController.getWebViewVersion();
      if (version == null) {
        if (!mounted) return;
        setState(() {
          _loading = false;
          _status = 'WebView2 Runtime не установлен. Установите Microsoft Edge WebView2.';
        });
        return;
      }

      final controller = WebviewController();
      await controller.initialize();

      controller.url.listen((url) {
        if (mounted) setState(() => _currentUrl = url);
      });
      controller.loadingState.listen((state) {
        if (!mounted) return;
        setState(() => _loading = state == LoadingState.loading);
      });
      controller.historyChanged.listen((history) {
        if (!mounted) return;
        setState(() {
          _canGoBack = history.canGoBack;
          _canGoForward = history.canGoForward;
        });
      });
      controller.onLoadError.listen((error) {
        if (mounted) setState(() => _status = 'Ошибка загрузки: $error');
      });

      await controller.loadUrl(_currentUrl);
      if (!mounted) {
        await controller.dispose();
        return;
      }
      setState(() => _controller = controller);
    } catch (error) {
      if (mounted) {
        setState(() {
          _loading = false;
          _status = 'Не удалось запустить WebView: $error';
        });
      }
    }
  }

  @override
  void dispose() {
    _input.dispose();
    _controller?.dispose();
    super.dispose();
  }

  Future<void> _open(String input) async {
    final uri = youtubeAddress(input);
    if (!Platform.isWindows) {
      await openExternalWeb(uri);
      if (mounted) setState(() => _status = 'Открыто в браузере: ${uri.host}');
      return;
    }
    final controller = _controller;
    if (controller == null) {
      if (mounted) setState(() => _status = 'WebView ещё не готов');
      return;
    }
    try {
      setState(() => _loading = true);
      _currentUrl = uri.toString();
      await controller.loadUrl(_currentUrl);
      if (mounted) setState(() => _status = 'Загружено: ${uri.host}');
    } catch (error) {
      if (mounted) setState(() => _status = 'Не удалось открыть: $error');
    }
  }

  Future<void> _goHome() => _open('');

  Future<void> _copy() async {
    await Clipboard.setData(ClipboardData(text: _currentUrl));
    if (mounted) setState(() => _status = 'Ссылка скопирована: $_currentUrl');
  }

  Future<void> _reload() async {
    try {
      await _controller?.reload();
    } catch (error) {
      if (mounted) setState(() => _status = 'Ошибка обновления: $error');
    }
  }

  Future<void> _goBack() async {
    if (!_canGoBack) return;
    try {
      await _controller?.goBack();
    } catch (_) {}
  }

  Future<void> _goForward() async {
    if (!_canGoForward) return;
    try {
      await _controller?.goForward();
    } catch (_) {}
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
            onPressed: _controller == null ? null : _reload,
            tooltip: 'Обновить',
          ),
          IconButton(
            icon: const Icon(Icons.arrow_back, size: 18),
            onPressed: _canGoBack ? _goBack : null,
            tooltip: 'Назад',
          ),
          IconButton(
            icon: const Icon(Icons.arrow_forward, size: 18),
            onPressed: _canGoForward ? _goForward : null,
            tooltip: 'Вперёд',
          ),
        ],
      ),
      const SizedBox(height: 8),
      Text(
        'Полноценный YouTube внутри приложения через WebView2.',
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
      if (Platform.isWindows)
        SizedBox(
          height: 400,
          child: _controller == null
              ? Center(
                  child: _loading
                      ? const CircularProgressIndicator(strokeWidth: 2)
                      : Text(_status ?? 'WebView недоступен', style: PortText.muted),
                )
              : Webview(_controller!),
        ),
      if (_status != null) ...[
        const SizedBox(height: 10),
        Text(_status!, style: PortText.small),
      ],
    ],
  );
}
