import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:flux/core_abstraction/server_config.dart';
import 'package:flux/engines/xray/xray_config_mapper.dart';
import 'package:flux/features/servers/popular_protocol_parsers.dart';

void main() {
  group('popular protocol parsers', () {
    test('VMess base64 JSON', () {
      final json = {
        'v': '2',
        'ps': 'Test VMess',
        'add': 'vm.example.com',
        'port': 443,
        'id': 'b831381d-6324-4d53-ad4f-8cda48b30811',
        'aid': '0',
        'net': 'ws',
        'type': 'none',
        'host': 'cdn.example.com',
        'path': '/vmess',
        'tls': 'tls',
        'sni': 'vm.example.com',
      };
      final link = 'vmess://${base64.encode(utf8.encode(jsonEncode(json)))}';
      final parsed = parseVmessLink(link);
      expect(parsed.name, 'Test VMess');
      expect(parsed.config, isA<VmessConfig>());
      final config = parsed.config as VmessConfig;
      expect(config.address, 'vm.example.com');
      expect(config.network, TransportNetwork.ws);
      expect(config.wsPath, '/vmess');
      expect(config.tls, true);
    });

    test('Trojan link', () {
      final parsed = parseTrojanLink(
        'trojan://password@tr.example.com:443?sni=tr.example.com&type=ws&path=%2Ftrojan#Trojan%20Test',
      );
      final config = parsed.config as TrojanConfig;
      expect(config.password, 'password');
      expect(config.network, TransportNetwork.ws);
      expect(config.wsPath, '/trojan');
      expect(config.sni, 'tr.example.com');
    });

    test('Shadowsocks SIP002 link', () {
      final credentials = base64.encode(utf8.encode('aes-256-gcm:password'));
      final parsed = parseShadowsocksLink(
        'ss://$credentials@ss.example.com:8388#SS%20Test',
      );
      final config = parsed.config as ShadowsocksConfig;
      expect(config.method, 'aes-256-gcm');
      expect(config.password, 'password');
      expect(config.address, 'ss.example.com');
      expect(config.port, 8388);
    });
  });

  group('protocol JSON round-trip', () {
    test('new configs dispatch through ServerConfig.fromJson', () {
      final configs = <ServerConfig>[
        VmessConfig(address: 'a', port: 1, uuid: 'u'),
        TrojanConfig(address: 'a', port: 1, password: 'p'),
        ShadowsocksConfig(address: 'a', port: 1, method: 'm', password: 'p'),
      ];
      for (final config in configs) {
        final restored = ServerConfig.fromJson(config.toJson());
        expect(restored.runtimeType, config.runtimeType);
      }
    });
  });

  group('xray config mapping', () {
    test('VMess outbound uses vnext + security', () {
      final config = buildXrayConfig(
        VmessConfig(address: 'a', port: 443, uuid: 'u', alterId: 0),
        socksPort: 1080,
        httpPort: 1081,
      );
      final outbound = config['outbounds'][0] as Map<String, dynamic>;
      expect(outbound['protocol'], 'vmess');
      final users = (outbound['settings']['vnext'][0]['users'] as List).first;
      expect(users['id'], 'u');
      expect(users['security'], 'auto');
    });

    test('Trojan outbound uses servers', () {
      final config = buildXrayConfig(
        TrojanConfig(address: 'a', port: 443, password: 'p'),
        socksPort: 1080,
        httpPort: 1081,
      );
      final outbound = config['outbounds'][0] as Map<String, dynamic>;
      expect(outbound['protocol'], 'trojan');
      expect(outbound['settings']['servers'][0]['password'], 'p');
    });

    test('Shadowsocks outbound uses servers + method', () {
      final config = buildXrayConfig(
        ShadowsocksConfig(address: 'a', port: 8388, method: 'aes-256-gcm', password: 'p'),
        socksPort: 1080,
        httpPort: 1081,
      );
      final outbound = config['outbounds'][0] as Map<String, dynamic>;
      expect(outbound['protocol'], 'shadowsocks');
      expect(outbound['settings']['servers'][0]['method'], 'aes-256-gcm');
    });

    test('VLESS WS transport is emitted', () {
      final config = buildXrayConfig(
        VlessConfig(
          address: 'a',
          port: 443,
          uuid: 'u',
          network: VlessNetwork.ws,
          security: VlessSecurity.tls,
          wsPath: '/ws',
          wsHost: 'cdn.example.com',
        ),
        socksPort: 1080,
        httpPort: 1081,
      );
      final outbound = config['outbounds'][0] as Map<String, dynamic>;
      final stream = outbound['streamSettings'] as Map<String, dynamic>;
      expect(stream['network'], 'ws');
      expect(stream['wsSettings']['path'], '/ws');
      expect(stream['wsSettings']['Host'], 'cdn.example.com');
    });
  });
}
