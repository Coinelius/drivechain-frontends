import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:sail_ui/sail_ui.dart';

const _channel = MethodChannel('bitwindow/titlebar');
int? _sent = -1;

/// Tints the Linux title bar like the Classic menu bar; other styles keep the system colour.
Future<void> tintTitleBar(SailThemeData theme) async {
  if (kIsWeb || !Platform.isLinux) {
    return;
  }
  final argb = theme.isClassic ? classicMenuBar(theme.windowColor ?? classicHighlight).toARGB32() : null;
  if (argb == _sent) {
    return;
  }
  _sent = argb;
  try {
    await _channel.invokeMethod<void>('setColor', argb);
  } on MissingPluginException {
    // A runner without the channel keeps its title bar.
  }
}
