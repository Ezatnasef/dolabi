import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image/image.dart' as image;

import '../../../core/l10n/generated/app_localizations.dart';
import '../../../core/services/manual_try_on_workflow.dart';

Future<Uint8List?> showTryOnMaskEditor(
  BuildContext context,
  Uint8List personImage,
) => showDialog<Uint8List>(
  context: context,
  barrierDismissible: false,
  builder: (context) => TryOnMaskEditorDialog(personImage: personImage),
);

class TryOnMaskEditorDialog extends StatefulWidget {
  const TryOnMaskEditorDialog({required this.personImage, super.key});

  final Uint8List personImage;

  @override
  State<TryOnMaskEditorDialog> createState() => _TryOnMaskEditorDialogState();
}

class _TryOnMaskEditorDialogState extends State<TryOnMaskEditorDialog> {
  final _strokes = <_MaskStroke>[];
  late final image.Image _decodedPerson;
  var _erase = false;
  var _showMaskOnly = false;
  var _brushFraction = 0.045;

  @override
  void initState() {
    super.initState();
    final decoded = image.decodeImage(widget.personImage);
    if (decoded == null) {
      throw const FormatException('The person image could not be decoded.');
    }
    _decodedPerson = decoded;
  }

  Offset _normalizedPosition(Offset localPosition, Size size) => Offset(
    (localPosition.dx / size.width).clamp(0, 1).toDouble(),
    (localPosition.dy / size.height).clamp(0, 1).toDouble(),
  );

  void _startStroke(DragStartDetails details, Size size) {
    setState(() {
      _strokes.add(
        _MaskStroke(
          points: [_normalizedPosition(details.localPosition, size)],
          erase: _erase,
        ),
      );
    });
  }

  void _extendStroke(DragUpdateDetails details, Size size) {
    if (_strokes.isEmpty) return;
    setState(
      () => _strokes.last.points.add(
        _normalizedPosition(details.localPosition, size),
      ),
    );
  }

  void _finish() {
    final mask = image.Image(
      width: _decodedPerson.width,
      height: _decodedPerson.height,
    );
    final brushRadius = math.max(
      1,
      (_decodedPerson.width * _brushFraction / 2).round(),
    );
    for (final stroke in _strokes) {
      final value = stroke.erase ? 0 : 255;
      if (stroke.points.length == 1) {
        _paintDab(mask, stroke.points.single, brushRadius, value);
        continue;
      }
      for (var index = 1; index < stroke.points.length; index++) {
        final start = stroke.points[index - 1];
        final end = stroke.points[index];
        final startX = start.dx * (mask.width - 1);
        final startY = start.dy * (mask.height - 1);
        final endX = end.dx * (mask.width - 1);
        final endY = end.dy * (mask.height - 1);
        final steps = math.max(
          1,
          math.max((endX - startX).abs(), (endY - startY).abs()).ceil(),
        );
        for (var step = 0; step <= steps; step++) {
          final fraction = step / steps;
          _paintDab(
            mask,
            Offset(
              startX + (endX - startX) * fraction,
              startY + (endY - startY) * fraction,
            ),
            brushRadius,
            value,
            normalized: false,
          );
        }
      }
    }
    final binaryMask = Uint8List.fromList(image.encodePng(mask));
    try {
      const ManualTryOnWorkflow().validateMask(
        binaryMask,
        width: _decodedPerson.width,
        height: _decodedPerson.height,
      );
    } on FormatException catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(error.message)));
      }
      return;
    }
    if (mounted) Navigator.of(context).pop(binaryMask);
  }

  void _paintDab(
    image.Image mask,
    Offset point,
    int radius,
    int value, {
    bool normalized = true,
  }) {
    final centerX = normalized
        ? (point.dx * (mask.width - 1)).round()
        : point.dx.round();
    final centerY = normalized
        ? (point.dy * (mask.height - 1)).round()
        : point.dy.round();
    for (var y = centerY - radius; y <= centerY + radius; y++) {
      if (y < 0 || y >= mask.height) continue;
      for (var x = centerX - radius; x <= centerX + radius; x++) {
        if (x < 0 ||
            x >= mask.width ||
            (x - centerX) * (x - centerX) + (y - centerY) * (y - centerY) >
                radius * radius) {
          continue;
        }
        mask.setPixelRgb(x, y, value, value, value);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context)!;
    final dialogHeight = MediaQuery.sizeOf(context).height * 0.9;
    final viewportHeight = math.min(
      360.0,
      MediaQuery.sizeOf(context).height * 0.34,
    );

    return Dialog(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: 460, maxHeight: dialogHeight),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  strings.tryOnMaskTitle,
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 8),
                Text(strings.tryOnMaskInstructions),
                const SizedBox(height: 12),
                Center(
                  child: SizedBox(
                    height: viewportHeight,
                    child: AspectRatio(
                      aspectRatio: _decodedPerson.width / _decodedPerson.height,
                      child: LayoutBuilder(
                        builder: (context, constraints) {
                          final size = Size(
                            constraints.maxWidth,
                            constraints.maxHeight,
                          );
                          return GestureDetector(
                            key: const ValueKey('try-on-mask-canvas'),
                            onPanStart: (details) =>
                                _startStroke(details, size),
                            onPanUpdate: (details) =>
                                _extendStroke(details, size),
                            child: Stack(
                              fit: StackFit.expand,
                              children: [
                                if (_showMaskOnly)
                                  const ColoredBox(color: Colors.black)
                                else
                                  Image.memory(
                                    widget.personImage,
                                    fit: BoxFit.fill,
                                  ),
                                CustomPaint(
                                  painter: _MaskPainter(
                                    strokes: _strokes,
                                    showMaskOnly: _showMaskOnly,
                                    brushFraction: _brushFraction,
                                  ),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                SegmentedButton<bool>(
                  segments: [
                    ButtonSegment(
                      value: false,
                      label: Text(strings.tryOnMaskBrush),
                      icon: const Icon(Icons.brush_outlined),
                    ),
                    ButtonSegment(
                      value: true,
                      label: Text(strings.tryOnMaskErase),
                      icon: const Icon(Icons.auto_fix_off_outlined),
                    ),
                  ],
                  selected: {_erase},
                  onSelectionChanged: (selection) =>
                      setState(() => _erase = selection.single),
                ),
                Row(
                  children: [
                    Expanded(
                      child: Slider(
                        value: _brushFraction,
                        min: 0.02,
                        max: 0.10,
                        divisions: 8,
                        label: strings.tryOnMaskBrush,
                        onChanged: (value) =>
                            setState(() => _brushFraction = value),
                      ),
                    ),
                    IconButton(
                      tooltip: strings.tryOnMaskClear,
                      onPressed: _strokes.isEmpty
                          ? null
                          : () => setState(_strokes.clear),
                      icon: const Icon(Icons.delete_sweep_outlined),
                    ),
                  ],
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(strings.tryOnMaskShowOnly),
                  value: _showMaskOnly,
                  onChanged: (value) => setState(() => _showMaskOnly = value),
                ),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => Navigator.of(context).pop(),
                        child: Text(strings.cancel),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: FilledButton(
                        onPressed: _strokes.isEmpty ? null : _finish,
                        child: Text(strings.tryOnMaskContinue),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _MaskStroke {
  _MaskStroke({required this.points, required this.erase});

  final List<Offset> points;
  final bool erase;
}

class _MaskPainter extends CustomPainter {
  const _MaskPainter({
    required this.strokes,
    required this.showMaskOnly,
    required this.brushFraction,
  });

  final List<_MaskStroke> strokes;
  final bool showMaskOnly;
  final double brushFraction;

  @override
  void paint(Canvas canvas, Size size) {
    if (showMaskOnly) {
      canvas.drawRect(Offset.zero & size, Paint()..color = Colors.black);
    } else {
      canvas.saveLayer(Offset.zero & size, Paint());
    }
    for (final stroke in strokes) {
      final paint = Paint()
        ..color = showMaskOnly
            ? (stroke.erase ? Colors.black : Colors.white)
            : const Color(0x99ff3030)
        ..style = PaintingStyle.stroke
        ..strokeWidth = size.width * brushFraction
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..isAntiAlias = true;
      if (!showMaskOnly && stroke.erase) {
        paint.blendMode = BlendMode.clear;
      }
      if (stroke.points.length == 1) {
        final point = stroke.points.single;
        canvas.drawCircle(
          Offset(point.dx * size.width, point.dy * size.height),
          size.width * brushFraction / 2,
          paint..style = PaintingStyle.fill,
        );
        continue;
      }
      final path = Path();
      for (var index = 0; index < stroke.points.length; index++) {
        final point = stroke.points[index];
        final position = Offset(point.dx * size.width, point.dy * size.height);
        if (index == 0) {
          path.moveTo(position.dx, position.dy);
        } else {
          path.lineTo(position.dx, position.dy);
        }
      }
      canvas.drawPath(path, paint);
    }
    if (!showMaskOnly) canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _MaskPainter oldDelegate) => true;
}
