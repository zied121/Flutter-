import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/widgets.dart';
import 'package:path_provider/path_provider.dart';

Future<String> saveMealPhoto(Uint8List bytes) async {
  final dir = await getApplicationDocumentsDirectory();
  final file = File(
    '${dir.path}/meal_${DateTime.now().millisecondsSinceEpoch}.jpg',
  );
  await file.writeAsBytes(bytes);
  return file.path;
}

Future<void> deleteMealPhoto(String? path) async {
  if (path == null) return;
  try {
    await File(path).delete();
  } catch (_) {}
}

bool mealPhotoExists(String path) => File(path).existsSync();

Widget mealPhotoView(String path) {
  return Image.file(
    File(path),
    height: 170,
    width: double.infinity,
    fit: BoxFit.cover,
  );
}
