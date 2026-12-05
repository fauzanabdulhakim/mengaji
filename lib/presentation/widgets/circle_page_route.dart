import 'package:material_ui/material_ui.dart';

/// Transisi route standar yang aman dan mulus di seluruh perangkat Android.
Route<T> createCirclePageRoute<T>({required Widget page}) {
  return MaterialPageRoute<T>(
    builder: (_) => page,
  );
}
