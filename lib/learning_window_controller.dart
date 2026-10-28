import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:screen_retriever/screen_retriever.dart';
import 'package:window_manager/window_manager.dart';

class LearningWindowController {
  Rect? _originalBounds;

  Future<void> expand() async {
    if (kIsWeb || !Platform.isWindows || _originalBounds != null) return;
    await windowManager.ensureInitialized();
    final current = await windowManager.getBounds();
    _originalBounds = current;
    var display = await screenRetriever.getPrimaryDisplay();
    for (final candidate in await screenRetriever.getAllDisplays()) {
      final position = candidate.visiblePosition ?? Offset.zero;
      final size = candidate.visibleSize ?? candidate.size;
      if ((position & size).contains(current.center)) {
        display = candidate;
        break;
      }
    }
    final visiblePosition = display.visiblePosition ?? Offset.zero;
    final visibleSize = display.visibleSize ?? display.size;
    final workArea = Rect.fromLTWH(
      visiblePosition.dx,
      visiblePosition.dy,
      visibleSize.width,
      visibleSize.height,
    );
    final extraWidth = 420.0;
    final targetWidth = (current.width + extraWidth).clamp(
      current.width,
      workArea.width,
    );
    final rightSpace = workArea.right - current.right;
    final targetLeft = rightSpace >= targetWidth - current.width
        ? current.left
        : (current.right - targetWidth).clamp(workArea.left, current.left);
    await windowManager.setBounds(
      Rect.fromLTWH(targetLeft, current.top, targetWidth, current.height),
      animate: true,
    );
  }

  Future<void> collapse() async {
    final original = _originalBounds;
    _originalBounds = null;
    if (original == null || kIsWeb || !Platform.isWindows) return;
    await windowManager.ensureInitialized();
    await windowManager.setBounds(original, animate: true);
  }
}
