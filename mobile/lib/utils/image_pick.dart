import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../widgets/common.dart';

/// Opens the device photo picker and returns the picked image's bytes, or
/// null if the user cancelled or picking failed (a snackbar explains why).
/// Works cross-platform, including Flutter web via a real file input.
Future<Uint8List?> pickImageBytes(BuildContext context) async {
  try {
    final file = await ImagePicker().pickImage(source: ImageSource.gallery, imageQuality: 85);
    if (file == null) return null;
    return await file.readAsBytes();
  } catch (_) {
    if (context.mounted) {
      slSnack(context, "Couldn't open the photo picker", icon: Icons.error_outline);
    }
    return null;
  }
}
