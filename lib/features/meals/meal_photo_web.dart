import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/widgets.dart';

Future<String> saveMealPhoto(Uint8List bytes) async {
  return 'data:image/jpeg;base64,${base64Encode(bytes)}';
}

Future<void> deleteMealPhoto(String? path) async {}

bool mealPhotoExists(String path) => path.startsWith('data:image/');

Widget mealPhotoView(String path) {
  final comma = path.indexOf(',');
  final bytes = base64Decode(comma >= 0 ? path.substring(comma + 1) : path);
  return Image.memory(
    bytes,
    height: 170,
    width: double.infinity,
    fit: BoxFit.cover,
  );
}
