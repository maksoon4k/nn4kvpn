import 'dart:io';

import 'package:flutter/widgets.dart';

/// Неподвижный пользовательский фон. `cover` заполняет любое окно без полос;
/// лишние края мягко кадрируются при изменении пропорций окна.
class ImageBackground extends StatelessWidget {
  final String filePath;
  const ImageBackground({super.key, required this.filePath});

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final ratio = MediaQuery.devicePixelRatioOf(context);
      // Bound decoded dimensions and round them so a live window resize does
      // not insert a different full-size image into the cache each frame.
      int pixels(double extent) => extent.isFinite
          ? ((extent * ratio / 256).ceil() * 256).clamp(256, 4096)
          : 4096;
      return Image(
        image: ResizeImage(
          FileImage(File(filePath)),
          width: pixels(constraints.maxWidth),
          height: pixels(constraints.maxHeight),
          policy: ResizeImagePolicy.fit,
        ),
        width: double.infinity,
        height: double.infinity,
        fit: BoxFit.cover,
        filterQuality: FilterQuality.medium,
        errorBuilder: (_, _, _) => const SizedBox.shrink(),
      );
    },
  );
}
