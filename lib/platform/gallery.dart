import 'dart:convert';
import 'dart:io';

import 'package:image_picker/image_picker.dart';

import '../domain/ledger.dart';
import 'android_local.dart';

Future<String?> pickGalleryPhoto({required int maxBytes}) async {
  final path = useAndroidLocal
      ? await AndroidLocal.channel.invokeMethod<String>('pickPhoto')
      : (await ImagePicker().pickImage(
          source: ImageSource.gallery,
          maxWidth: 640,
          maxHeight: 640,
          imageQuality: 80,
        ))?.path;
  if (path == null) return null;
  final file = File(path);
  if (await file.length() > maxBytes) {
    throw const LedgerError('photoTooLarge');
  }
  return base64Encode(await file.readAsBytes());
}
