import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:uuid/uuid.dart';

import '../../app/dialog_style.dart';
import '../../core_abstraction/app_settings_provider.dart';
import '../../core_abstraction/core_config_provider.dart';
import '../../core_abstraction/proxy_node.dart';
import '../../core_abstraction/server_config.dart';
import '../../l10n/strings.dart';
import '../../widgets/port_ui/port_ui.dart';
import 'apply_mj_payload.dart';
import 'subscription_import.dart';

/// Небольшой диалог по центру окна для добавления `vless://` ссылки или
/// подписки — обычный `PortDialog`, а не полноразмерный Sheet: так привычнее
/// выглядит и не отвлекает на весь экран ради одного поля ввода.
///
/// [initialLink] позволяет предзаполнить поле — используется диплинком
/// `flux://add/...` и глобальной вставкой по Ctrl+V.
class ImportSubscriptionSheet extends ConsumerStatefulWidget {
  final String? initialLink;

  const ImportSubscriptionSheet({super.key, this.initialLink});

  @override
  ConsumerState<ImportSubscriptionSheet> createState() =>
      _ImportSubscriptionSheetState();
}

class _ImportSubscriptionSheetState
    extends ConsumerState<ImportSubscriptionSheet> {
  late final _linkController = TextEditingController(
    text: widget.initialLink ?? '',
  );
  bool _loading = false;
  String? _error;

  @override
  void dispose() {
    _linkController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final link = _linkController.text.trim();
    if (link.isEmpty) return;

    setState(() {
      _loading = true;
      _error = null;
    });

    final autoGroup = ref.read(appSettingsProvider).autoGroupSubscriptions;
    final result = await importLink(link, autoGroup: autoGroup);
    if (!mounted) return;

    switch (result) {
      case SingleServerImportResult(:final leaf):
        ref.read(coreConfigProvider.notifier).addServers([leaf]);
        Navigator.of(context).pop();
      case SubscriptionImportResultOk(:final subscription):
        final existing = findSubscriptionByUrl(
          ref.read(coreConfigProvider).subscriptions,
          subscription.url,
        );
        if (existing != null) {
          final refreshed = await refreshSubscription(
            existing,
            autoGroup: autoGroup,
          );
          if (!mounted) return;
          if (refreshed case SubscriptionImportResultOk(:final subscription)) {
            ref.read(coreConfigProvider.notifier).updateSubscription(subscription);
          }
        } else {
          ref.read(coreConfigProvider.notifier).addSubscription(subscription);
        }
        Navigator.of(context).pop();
      case MjImportResultOk(:final payload):
        applyMjPayload(ref, payload);
        Navigator.of(context).pop();
      case LinkImportFailure(:final reason):
        setState(() {
          _loading = false;
          _error = reason;
        });
    }
  }

  @override
  Widget build(BuildContext context) {
    return PortDialog(
      title: Text(S.addServer),
      description: Text(S.subscriptionOrVlessLinkDescription),
      actions: [
        PortButton.outline(
          onPressed: _loading
              ? null
              : () => showManualVlessDialog(context),
          child: const Text('VLESS вручную'),
        ),
        PortButton(
          onPressed: _loading ? null : _submit,
          child: Text(_loading ? S.adding : S.add),
        ),
      ],
      child: SizedBox(
        width: 380,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            PortInput(
              controller: _linkController,
              placeholder: S.linkPlaceholder,
              enabled: !_loading,
              autofocus: true,
              onSubmitted: (_) => _submit(),
            ),
            if (_error != null) ...[
              const SizedBox(height: 10),
              Text(
                _error!,
                style: PortText.muted.copyWith(
                  color: const Color(0xFFF87171),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Показывает диалог добавления сервера по центру окна.
Future<void> showAddServerDialog(
  BuildContext context, {
  String? initialLink,
}) {
  return showPortDialog(
    context: context,
    barrierColor: dialogBarrierColor,
    builder: (_) => ImportSubscriptionSheet(initialLink: initialLink),
  );
}

/// Ручной ввод VLESS-сервера без ссылки — conveniences для пользователя,
/// который хочет просто вставить UUID/адрес, не собирая vless:// URL.
class ManualVlessDialog extends ConsumerStatefulWidget {
  const ManualVlessDialog({super.key});

  @override
  ConsumerState<ManualVlessDialog> createState() => _ManualVlessDialogState();
}

class _ManualVlessDialogState extends ConsumerState<ManualVlessDialog> {
  final _address = TextEditingController();
  final _port = TextEditingController(text: '443');
  final _uuid = TextEditingController();
  final _name = TextEditingController();
  final _sni = TextEditingController();
  final _password = TextEditingController(); // publicKey для Reality
  final _shortId = TextEditingController();
  final _path = TextEditingController();
  VlessSecurity _security = VlessSecurity.reality;
  VlessNetwork _network = VlessNetwork.tcp;
  String? _error;

  @override
  void dispose() {
    _address.dispose();
    _port.dispose();
    _uuid.dispose();
    _name.dispose();
    _sni.dispose();
    _password.dispose();
    _shortId.dispose();
    _path.dispose();
    super.dispose();
  }

  void _save() {
    final address = _address.text.trim();
    final port = int.tryParse(_port.text.trim()) ?? 0;
    final uuid = _uuid.text.trim();
    if (address.isEmpty || port <= 0 || uuid.isEmpty) {
      setState(() => _error = 'Укажите адрес, порт и UUID');
      return;
    }
    final config = VlessConfig(
      address: address,
      port: port,
      uuid: uuid,
      network: _network,
      security: _security,
      flow: _security == VlessSecurity.reality ? 'xtls-rprx-vision' : null,
      sni: _sni.text.trim().isEmpty ? null : _sni.text.trim(),
      publicKey: _password.text.trim().isEmpty ? null : _password.text.trim(),
      shortId: _shortId.text.trim().isEmpty ? null : _shortId.text.trim(),
      wsPath: _network == VlessNetwork.ws && _path.text.trim().isNotEmpty
          ? _path.text.trim()
          : null,
      xhttpPath: _network == VlessNetwork.xhttp && _path.text.trim().isNotEmpty
          ? _path.text.trim()
          : null,
    );
    const id = Uuid();
    final leaf = ServerLeaf(
      id: id.v4(),
      name: _name.text.trim().isEmpty ? address : _name.text.trim(),
      variants: [
        ConnectionVariant(
          id: id.v4(),
          label: '${_network.name.toUpperCase()} ${_security.name.toUpperCase()}',
          config: config,
        ),
      ],
    );
    ref.read(coreConfigProvider.notifier).addServers([leaf]);
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) => PortDialog(
    title: const Text('VLESS вручную'),
    description: const Text('Без ссылки — просто заполните поля сервера.'),
    actions: [
      PortButton(onPressed: _save, child: const Text('Добавить')),
    ],
    child: SizedBox(
      width: 420,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          PortInput(controller: _name, placeholder: 'Имя (необязательно)'),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                flex: 3,
                child: PortInput(controller: _address, placeholder: 'Адрес'),
              ),
              const SizedBox(width: 8),
              Expanded(
                flex: 1,
                child: PortInput(controller: _port, placeholder: 'Порт'),
              ),
            ],
          ),
          const SizedBox(height: 8),
          PortInput(controller: _uuid, placeholder: 'UUID'),
          const SizedBox(height: 12),
          Text('Транспорт', style: PortText.small),
          const SizedBox(height: 6),
          PortSelect<VlessNetwork>(
            initialValue: _network,
            onChanged: (v) {
              if (v != null) setState(() => _network = v);
            },
            options: [
              PortSelectOption(value: VlessNetwork.tcp, child: const Text('TCP')),
              PortSelectOption(value: VlessNetwork.ws, child: const Text('WebSocket')),
              PortSelectOption(value: VlessNetwork.grpc, child: const Text('gRPC')),
              PortSelectOption(value: VlessNetwork.xhttp, child: const Text('XHTTP')),
            ],
            selectedOptionBuilder: (_, v) => Text(v.name.toUpperCase()),
          ),
          const SizedBox(height: 8),
          Text('Безопасность', style: PortText.small),
          const SizedBox(height: 6),
          PortSelect<VlessSecurity>(
            initialValue: _security,
            onChanged: (v) {
              if (v != null) setState(() => _security = v);
            },
            options: [
              PortSelectOption(value: VlessSecurity.none, child: const Text('Без TLS')),
              PortSelectOption(value: VlessSecurity.tls, child: const Text('TLS')),
              PortSelectOption(value: VlessSecurity.reality, child: const Text('Reality')),
            ],
            selectedOptionBuilder: (_, v) => Text(v.name.toUpperCase()),
          ),
          const SizedBox(height: 8),
          PortInput(controller: _sni, placeholder: 'SNI / serverName'),
          if (_security == VlessSecurity.reality) ...[
            const SizedBox(height: 8),
            PortInput(controller: _password, placeholder: 'PublicKey (pbk)'),
            const SizedBox(height: 8),
            PortInput(controller: _shortId, placeholder: 'ShortId (sid)'),
          ],
          if (_network == VlessNetwork.ws || _network == VlessNetwork.xhttp) ...[
            const SizedBox(height: 8),
            PortInput(controller: _path, placeholder: 'Path'),
          ],
          if (_error != null) ...[
            const SizedBox(height: 8),
            Text(
              _error!,
              style: PortText.muted.copyWith(color: const Color(0xFFF87171)),
            ),
          ],
        ],
      ),
    ),
  );
}

Future<void> showManualVlessDialog(BuildContext context) {
  return showPortDialog(
    context: context,
    barrierColor: dialogBarrierColor,
    builder: (_) => const ManualVlessDialog(),
  );
}
