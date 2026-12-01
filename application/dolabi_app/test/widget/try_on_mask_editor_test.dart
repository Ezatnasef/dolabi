import 'dart:typed_data';

import 'package:dolabi/core/l10n/generated/app_localizations.dart';
import 'package:dolabi/core/services/manual_try_on_workflow.dart';
import 'package:dolabi/features/try_on/presentation/try_on_mask_editor.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as image;

void main() {
  testWidgets('creates a reviewed binary mask from a drawn clothing region', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final personBytes = Uint8List.fromList(
      image.encodePng(image.Image(width: 240, height: 320)),
    );
    Future<Uint8List?>? result;

    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () {
                result = showTryOnMaskEditor(context, personBytes);
              },
              child: const Text('Open mask editor'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open mask editor'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    final canvas = find.byKey(const ValueKey('try-on-mask-canvas'));
    final canvasRect = tester.getRect(canvas);
    await tester.dragFrom(
      Offset(canvasRect.left + canvasRect.width * 0.3, canvasRect.center.dy),
      Offset(canvasRect.width * 0.4, 0),
    );
    await tester.pump();
    await tester.ensureVisible(find.text('Show black-and-white mask'));
    await tester.pump();
    await tester.tap(find.text('Show black-and-white mask'));
    await tester.pump();
    await tester.ensureVisible(find.text('Use this mask'));
    await tester.pump();
    await tester.tap(find.text('Use this mask'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    final bytes = await result;
    expect(bytes, isNotNull);
    const workflow = ManualTryOnWorkflow();
    workflow.validateMask(bytes!, width: 240, height: 320);

    final decoded = image.decodePng(bytes)!;
    var whitePixels = 0;
    for (var y = 0; y < decoded.height; y++) {
      for (var x = 0; x < decoded.width; x++) {
        if (decoded.getPixel(x, y).r == 255) whitePixels++;
      }
    }
    expect(whitePixels, greaterThan(0));
    expect(whitePixels, lessThan(decoded.width * decoded.height));
  });
}
