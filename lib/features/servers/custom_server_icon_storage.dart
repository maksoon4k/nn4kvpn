import 'dart:io';

import 'package:path_provider/path_provider.dart';
import 'package:uuid/uuid.dart';

/// Стабильная локальная копия пользовательской иконки сервера: оригинал
/// может быть на съёмном носителе — иконка от этого не пропадёт.
Future<String> importServerIcon(String sourcePath) async {
  final support = await getApplicationSupportDirectory();
  final dir = Directory('${support.path}/server-icons');
  if (!await dir.exists()) await dir.create(recursive: true);
  final extension = _extension(sourcePath);
  final name = '${const Uuid().v4()}$extension';
  final target = File('${dir.path}/$name');
  await File(sourcePath).copy(target.path);
  return target.path;
}

Future<void> deleteServerIcon(String path) async {
  try {
    final file = File(path);
    if (await file.exists()) await file.delete();
  } catch (_) {}
}

String _extension(String path) {
  final index = path.lastIndexOf('.');
  if (index < 0 || index == path.length - 1) return '.png';
  final ext = path.substring(index).toLowerCase();
  const allowed = {'.png', '.jpg', '.jpeg', '.webp', '.bmp', '.gif'};
  return allowed.contains(ext) ? ext : '.png';
}
