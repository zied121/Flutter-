import 'dart:typed_data';

import 'package:flutter/widgets.dart';

Future<String> saveMealPhoto(Uint8List bytes) async => '';

Future<void> deleteMealPhoto(String? path) async {}

bool mealPhotoExists(String path) => false;

Widget mealPhotoView(String path) => const SizedBox.shrink();
