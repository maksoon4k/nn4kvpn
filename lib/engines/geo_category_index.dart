import 'dart:io';
import 'dart:isolate';

import '../core_abstraction/geo_dat_format.dart';
import 'geo_assets.dart';

final _indexes = <String, (DateTime, int, Future<List<String>>)>{};

Future<List<String>> geositeCategoryNames() => _loadNames(geositeFilePath());
Future<List<String>> geoipCategoryNames() => _loadNames(geoipFilePath());

Future<List<String>> _loadNames(String path) async {
  final stat = await File(path).stat();
  if (stat.type != FileSystemEntityType.file || stat.size > maxGeoAssetBytes) {
    _indexes.remove(path);
    return const [];
  }
  final cached = _indexes[path];
  if (cached != null && cached.$1 == stat.modified && cached.$2 == stat.size) {
    return cached.$3;
  }
  final names = Isolate.run(() async {
    try {
      return parseGeoCategoryNames(await File(path).readAsBytes());
    } on FileSystemException {
      return <String>[];
    } on FormatException {
      return <String>[];
    }
  });
  _indexes[path] = (stat.modified, stat.size, names);
  return names;
}
