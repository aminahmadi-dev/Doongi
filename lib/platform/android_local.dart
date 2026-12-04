import 'package:flutter/services.dart';

const useAndroidLocal = bool.fromEnvironment('DOONGI_ANDROID_LOCAL');

class AndroidLocal {
  static const channel = MethodChannel('app.doongi/android-local');
}
