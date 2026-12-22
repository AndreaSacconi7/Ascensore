import 'dart:io';

import 'package:flutter/services.dart';

/// Tests draw text with a placeholder font of wide squares: loads the app's own, so that sizes are the real ones.
Future<void> loadAppFonts() async {
  const fonts = {'Lilita One': 'LilitaOne-Regular.ttf', 'Nunito': 'Nunito.ttf'};
  for (final MapEntry(key: family, value: file) in fonts.entries) {
    final bytes = File('assets/fonts/$file').readAsBytesSync();
    await (FontLoader(family)..addFont(Future.value(ByteData.sublistView(bytes)))).load();
  }
}
