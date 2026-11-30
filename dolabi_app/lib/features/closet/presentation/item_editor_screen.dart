import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_cropper/image_cropper.dart';
import 'package:image_picker/image_picker.dart';
import 'package:permission_handler/permission_handler.dart';

import '../../../core/l10n/generated/app_localizations.dart';
import '../../../core/services/clothing_classifier.dart';
import '../../../core/services/local_image_storage.dart';
import '../../../core/services/photo_permission_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../providers/app_providers.dart';
import '../../../shared/models/models.dart';
import '../../../shared/widgets/app_widgets.dart';
import '../../../shared/widgets/photo_preview.dart';

class ItemEditorScreen extends ConsumerStatefulWidget {
  const ItemEditorScreen({this.itemId, super.key});

  final int? itemId;

  @override
  ConsumerState<ItemEditorScreen> createState() => _ItemEditorScreenState();
}

class _ItemEditorScreenState extends ConsumerState<ItemEditorScreen> {
  final _picker = ImagePicker();
  final _imageStorage = const LocalImageStorage();
  final _name = TextEditingController();
  final _brand = TextEditingController();
  final _material = TextEditingController();
  final _notes = TextEditingController();
  final _price = TextEditingController();
  ClothingCategory _category = ClothingCategory.tops;
  String _color = 'Ivory';
  int _colorValue = 0xFFEDE7D8;
  final Set<Season> _seasons = {Season.spring, Season.autumn};
  final Set<String> _styles = {'casual'};
  String? _photoPath;
  String? _originalPhotoPath;
  String? _classificationNotice;
  final Set<String> _pendingPhotoPaths = {};
  var _analyzing = false;
  var _saving = false;
  var _initialized = false;

  static const _knownColors = <(String, int)>[
    ('Ivory', 0xFFEDE7D8),
    ('Black', 0xFF292934),
    ('Sage', 0xFFADC5B1),
    ('Blue', 0xFF657D9D),
    ('Rose', 0xFFDAB8B6),
    ('Camel', 0xFFC5A27E),
    ('Lilac', 0xFFB7A9CE),
    ('White', 0xFFE1E0DA),
  ];

  @override
  void dispose() {
    unawaited(_discardPendingImages());
    _name.dispose();
    _brand.dispose();
    _material.dispose();
    _notes.dispose();
    _price.dispose();
    super.dispose();
  }

  Future<void> _discardPendingImages() async {
    for (final imagePath in _pendingPhotoPaths) {
      try {
        await _imageStorage.deleteImage(imagePath);
      } catch (error) {
        debugPrint('Could not remove an unsaved wardrobe image: $error');
      }
    }
  }

  void _initialize(ClothingItem item) {
    if (_initialized) return;
    _initialized = true;
    _name.text = item.name;
    _brand.text = item.brand ?? '';
    _material.text = item.material;
    _notes.text = item.notes ?? '';
    _price.text = item.price?.toString() ?? '';
    _category = item.category;
    _color = item.color;
    _colorValue = item.colorValue;
    _seasons
      ..clear()
      ..addAll(item.seasons);
    _styles
      ..clear()
      ..addAll(item.styles);
    _photoPath = item.photoPath;
    _originalPhotoPath = item.photoPath;
  }

  Future<bool> _requestPermission(ImageSource source) async {
    final strings = AppLocalizations.of(context)!;
    final camera = source == ImageSource.camera;
    final accepted = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(strings.permissionTitle),
        content: Text(
          camera ? strings.permissionCamera : strings.permissionPhotos,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(strings.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(strings.onboardingNext),
          ),
        ],
      ),
    );
    if (accepted != true) return false;
    final status = await PhotoPermissionService.request(camera: camera);
    if (status.isGranted || status.isLimited) return true;
    if (!mounted) return false;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          camera ? strings.permissionCamera : strings.permissionPhotos,
        ),
        action: status.isPermanentlyDenied
            ? SnackBarAction(
                label: strings.settings,
                onPressed: openAppSettings,
              )
            : null,
      ),
    );
    return false;
  }

  Future<void> _pickImage(ImageSource source) async {
    if (!await _requestPermission(source)) return;
    try {
      final picked = await _picker.pickImage(
        source: source,
        imageQuality: 88,
        maxWidth: 2048,
        maxHeight: 3072,
      );
      if (picked == null || !mounted) return;
      final cropTitle = AppLocalizations.of(context)!.newItem;
      final sourcePath = kIsWeb
          ? picked.path
          : (await ImageCropper().cropImage(
                  sourcePath: picked.path,
                  uiSettings: [
                    AndroidUiSettings(
                      toolbarTitle: cropTitle,
                      lockAspectRatio: false,
                    ),
                    IOSUiSettings(title: cropTitle),
                  ],
                ))?.path ??
                picked.path;
      final destination = kIsWeb
          ? sourcePath
          : await _imageStorage.saveImage(
              sourcePath: sourcePath,
              prefix: 'dolabi_clothing',
            );
      if (!mounted) {
        await _imageStorage.deleteImage(destination);
        return;
      }
      final previousPhoto = _photoPath;
      final classifier = ref.read(clothingClassifierProvider);
      final imageBytes = kIsWeb ? await picked.readAsBytes() : null;
      setState(() {
        _photoPath = destination;
        _classificationNotice = null;
        _analyzing = classifier.isAvailable;
      });
      if (!kIsWeb) _pendingPhotoPaths.add(destination);
      if (previousPhoto != null && _pendingPhotoPaths.remove(previousPhoto)) {
        await _imageStorage.deleteImage(previousPhoto);
      }
      final tags = await classifier.classify(
        destination,
        imageBytes: imageBytes,
      );
      if (!mounted) return;
      if (tags == null) {
        setState(
          () =>
              _classificationNotice = AppLocalizations.of(context)!
                  .classifierUnavailable,
        );
        return;
      }
      if (!tags.confidence.isFinite ||
          tags.confidence < minConfidenceForAutomaticTags) {
        setState(
          () =>
              _classificationNotice = AppLocalizations.of(context)!
                  .classifierLowConfidence,
        );
        return;
      }
      final swatch = _knownColors
          .where((value) => value.$1.toLowerCase() == tags.color.toLowerCase())
          .firstOrNull;
      setState(() {
        _category = tags.category;
        _color = tags.color;
        _colorValue = tags.colorValue ?? swatch?.$2 ?? _colorValue;
        _classificationNotice = AppLocalizations.of(context)!
            .classifierTagsApplied;
        _seasons
          ..clear()
          ..addAll(tags.seasons);
        _styles
          ..clear()
          ..addAll(tags.styles);
        _material.text = tags.material;
      });
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppLocalizations.of(context)!.errorGeneric)),
      );
    } finally {
      if (mounted) setState(() => _analyzing = false);
    }
  }

  Future<void> _save(ClothingItem? existing) async {
    if (_name.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppLocalizations.of(context)!.nameHint)),
      );
      return;
    }
    setState(() => _saving = true);
    try {
      final item = ClothingItem(
        id: existing?.id ?? 0,
        name: _name.text.trim(),
        category: _category,
        color: _color,
        colorValue: _colorValue,
        seasons: _seasons.toList(),
        styles: _styles.toList(),
        material: _material.text.trim(),
        brand: _brand.text.trim().isEmpty ? null : _brand.text.trim(),
        notes: _notes.text.trim().isEmpty ? null : _notes.text.trim(),
        photoPath: _photoPath,
        price: double.tryParse(_price.text.trim()),
        timesWorn: existing?.timesWorn ?? 0,
        lastWornAt: existing?.lastWornAt,
        isFavorite: existing?.isFavorite ?? false,
        inLaundry: existing?.inLaundry ?? false,
        createdAt: existing?.createdAt ?? DateTime.now(),
      );
      await ref.read(wardrobeRepositoryProvider).saveItem(item);
      ref.invalidate(itemsProvider);
      if (_originalPhotoPath != _photoPath) {
        try {
          await _imageStorage.deleteImage(_originalPhotoPath);
        } catch (error) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  '${AppLocalizations.of(context)!.saveSuccess} $error',
                ),
              ),
            );
          }
        }
      }
      _pendingPhotoPaths.clear();
      if (!mounted) return;
      final viewCloset = await showModalBottomSheet<bool>(
        context: context,
        showDragHandle: true,
        builder: (context) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.page),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: AppSpacing.quickActionIcon,
                  height: AppSpacing.quickActionIcon,
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.primaryContainer,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.check_rounded,
                    color: Theme.of(context).colorScheme.primary,
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                Text(
                  AppLocalizations.of(context)!.itemSaved,
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(item.name),
                const SizedBox(height: AppSpacing.lg),
                PrimaryButton(
                  key: const ValueKey('item-saved-view-closet'),
                  label: AppLocalizations.of(context)!.viewCloset,
                  onPressed: () => Navigator.pop(context, true),
                  icon: Icons.checkroom_rounded,
                ),
              ],
            ),
          ),
        ),
      );
      if (!mounted) return;
      context.pop();
      if (viewCloset == true && mounted) context.go('/closet');
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              '${AppLocalizations.of(context)!.errorGeneric} $error',
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context)!;
    final existing = widget.itemId == null
        ? null
        : ref
              .watch(itemsProvider)
              .valueOrNull
              ?.where((item) => item.id == widget.itemId)
              .firstOrNull;
    if (existing != null) _initialize(existing);
    return Scaffold(
      appBar: AppBar(
        title: Text(existing == null ? strings.newItem : strings.edit),
      ),
      body: SafeArea(
        child: Stack(
          children: [
            ListView(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.page,
                0,
                AppSpacing.page,
                100,
              ),
              children: [
                _photoField(strings),
                if (_classificationNotice != null) ...[
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    _classificationNotice!,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
                const SizedBox(height: AppSpacing.lg),
                TextField(
                  key: const ValueKey('item-form-name'),
                  controller: _name,
                  decoration: InputDecoration(labelText: strings.name),
                  textCapitalization: TextCapitalization.words,
                ),
                const SizedBox(height: AppSpacing.md),
                DropdownButtonFormField<ClothingCategory>(
                  initialValue: _category,
                  decoration: InputDecoration(labelText: strings.category),
                  items: ClothingCategory.values
                      .map(
                        (value) => DropdownMenuItem(
                          value: value,
                          child: Text(categoryLabel(strings, value)),
                        ),
                      )
                      .toList(),
                  onChanged: (value) => setState(
                    () => _category = value ?? ClothingCategory.tops,
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),
                Text(
                  strings.color,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: AppSpacing.sm),
                InkWell(
                  key: const ValueKey('item-color-picker-open'),
                  borderRadius: BorderRadius.circular(AppSpacing.cardRadius),
                  onTap: _chooseColor,
                  child: Container(
                    padding: const EdgeInsets.all(AppSpacing.sm),
                    decoration: BoxDecoration(
                      color: Theme.of(context).colorScheme.surfaceContainerLow,
                      borderRadius: BorderRadius.circular(
                        AppSpacing.cardRadius,
                      ),
                      border: Border.all(
                        color: Theme.of(context).colorScheme.outlineVariant,
                      ),
                    ),
                    child: Row(
                      children: [
                        Container(
                          key: const ValueKey('item-color-preview'),
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(
                            color: Color(_colorValue),
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: Theme.of(context)
                                  .colorScheme
                                  .outlineVariant,
                            ),
                          ),
                          child: const Icon(Icons.palette_outlined, size: 20),
                        ),
                        const SizedBox(width: AppSpacing.md),
                        Expanded(
                          child: Text(
                            '${colorLabel(strings, _color)} · ${formatHexColor(_colorValue)}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.bodyLarge,
                          ),
                        ),
                        const Icon(Icons.tune_rounded),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),
                Text(
                  strings.season,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                Wrap(
                  spacing: AppSpacing.sm,
                  children: Season.values.map((season) {
                    final selected = _seasons.contains(season);
                    return FilterChip(
                      label: Text(seasonLabel(strings, season)),
                      selected: selected,
                      onSelected: (value) => setState(() {
                        value ? _seasons.add(season) : _seasons.remove(season);
                      }),
                    );
                  }).toList(),
                ),
                const SizedBox(height: AppSpacing.md),
                Text(
                  strings.stylePreferences,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                Wrap(
                  spacing: AppSpacing.sm,
                  children:
                      [
                        ('casual', strings.casual),
                        ('smart', strings.smart),
                        ('sporty', strings.sporty),
                        ('modest', strings.modest),
                        ('streetwear', strings.streetwear),
                      ].map((style) {
                        final selected = _styles.contains(style.$1);
                        return FilterChip(
                          label: Text(style.$2),
                          selected: selected,
                          onSelected: (value) => setState(() {
                            value
                                ? _styles.add(style.$1)
                                : _styles.remove(style.$1);
                          }),
                        );
                      }).toList(),
                ),
                const SizedBox(height: AppSpacing.md),
                TextField(
                  controller: _material,
                  decoration: InputDecoration(labelText: strings.material),
                ),
                const SizedBox(height: AppSpacing.md),
                TextField(
                  controller: _brand,
                  decoration: InputDecoration(labelText: strings.brand),
                ),
                const SizedBox(height: AppSpacing.md),
                TextField(
                  controller: _price,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: InputDecoration(labelText: strings.purchasePrice),
                ),
                const SizedBox(height: AppSpacing.md),
                TextField(
                  controller: _notes,
                  maxLines: 3,
                  decoration: InputDecoration(labelText: strings.notes),
                ),
                const SizedBox(height: AppSpacing.lg),
                PrimaryButton(
                  key: const ValueKey('item-form-save'),
                  label: strings.save,
                  onPressed: _saving || _analyzing
                      ? null
                      : () => _save(existing),
                  icon: Icons.check_rounded,
                ),
              ],
            ),
            if (_analyzing)
              Positioned.fill(
                child: ColoredBox(
                  color: AppColors.scrim,
                  child: Center(
                    child: Card(
                      child: Padding(
                        padding: const EdgeInsets.all(AppSpacing.lg),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const CircularProgressIndicator(),
                            const SizedBox(height: AppSpacing.md),
                            Text(strings.analyzing),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _chooseColor() async {
    final selectedColor = await showDialog<int>(
      context: context,
      builder: (context) => ColorSpectrumDialog(initialColor: _colorValue),
    );
    if (selectedColor == null || !mounted) return;
    setState(() {
      _colorValue = selectedColor;
      _color = formatHexColor(selectedColor);
    });
  }

  Widget _photoField(AppLocalizations strings) => SizedBox(
    height: AppSpacing.itemPreviewHeight,
    child: Stack(
      fit: StackFit.expand,
      children: [
        if (_photoPath != null)
          ClipRRect(
            borderRadius: BorderRadius.circular(AppSpacing.cardRadius),
            child: buildPhotoPreview(
              _photoPath!,
              fit: BoxFit.cover,
              errorBuilder: (context, error, stackTrace) => Container(
                color: Theme.of(context).colorScheme.primaryContainer,
                child: Icon(
                  Icons.broken_image_outlined,
                  color: Theme.of(context).colorScheme.primary,
                ),
              ),
            ),
          )
        else
          Container(
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.primaryContainer,
              borderRadius: BorderRadius.circular(AppSpacing.cardRadius),
            ),
            child: Icon(
              Icons.add_a_photo_outlined,
              size: 48,
              color: Theme.of(context).colorScheme.primary,
            ),
          ),
        Positioned(
          bottom: AppSpacing.sm,
          left: AppSpacing.sm,
          right: AppSpacing.sm,
          child: Row(
            children: [
              Expanded(
                child: FilledButton.tonalIcon(
                  onPressed: _analyzing
                      ? null
                      : () => _pickImage(ImageSource.gallery),
                  icon: const Icon(Icons.photo_library_outlined),
                  label: Text(strings.gallery),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: FilledButton.icon(
                  onPressed: _analyzing
                      ? null
                      : () => _pickImage(ImageSource.camera),
                  icon: const Icon(Icons.camera_alt_outlined),
                  label: Text(strings.camera),
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

String formatHexColor(int colorValue) {
  final color = Color(colorValue).toARGB32();
  final alpha = (color >> 24) & 0xff;
  final rgb = color & 0x00ffffff;
  final hex = rgb.toRadixString(16).padLeft(6, '0').toUpperCase();
  if (alpha == 0xff) return '#$hex';
  return '#${alpha.toRadixString(16).padLeft(2, '0').toUpperCase()}$hex';
}

int? parseHexColor(String input) {
  final hex = input.trim().replaceFirst(RegExp(r'^#'), '');
  if (hex.length != 6 && hex.length != 8) return null;
  if (!RegExp(r'^[0-9a-fA-F]+$').hasMatch(hex)) return null;
  final value = int.tryParse(hex, radix: 16);
  if (value == null) return null;
  return hex.length == 6 ? 0xff000000 | value : value;
}

class ColorSpectrumDialog extends StatefulWidget {
  const ColorSpectrumDialog({required this.initialColor, super.key});

  final int initialColor;

  @override
  State<ColorSpectrumDialog> createState() => _ColorSpectrumDialogState();
}

class _ColorSpectrumDialogState extends State<ColorSpectrumDialog> {
  late HSVColor _selected;
  late final TextEditingController _hex;
  var _hexIsValid = true;

  @override
  void initState() {
    super.initState();
    _selected = HSVColor.fromColor(Color(widget.initialColor));
    _hex = TextEditingController(text: formatHexColor(widget.initialColor));
  }

  @override
  void dispose() {
    _hex.dispose();
    super.dispose();
  }

  Color get _color => _selected.toColor();

  void _updateColor(HSVColor color) {
    setState(() {
      _selected = color;
      _hexIsValid = true;
      _hex.value = TextEditingValue(
        text: formatHexColor(color.toColor().toARGB32()),
        selection: TextSelection.collapsed(
          offset: formatHexColor(color.toColor().toARGB32()).length,
        ),
      );
    });
  }

  void _updateFromHex(String value) {
    final parsed = parseHexColor(value);
    setState(() {
      _hexIsValid = parsed != null;
      if (parsed != null) _selected = HSVColor.fromColor(Color(parsed));
    });
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context)!;
    final color = _color;
    final squareSize = math.min(
      280.0,
      (MediaQuery.sizeOf(context).height - 210).clamp(150.0, 280.0),
    );
    return AlertDialog(
      title: Text(strings.color),
      content: SingleChildScrollView(
        child: SizedBox(
          width: 320,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    key: const ValueKey('color-picker-preview'),
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: color,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: Theme.of(context).colorScheme.outlineVariant,
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Text(
                    formatHexColor(color.toARGB32()),
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const Spacer(),
                  Text('HEX', style: Theme.of(context).textTheme.labelLarge),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              Semantics(
                label: '${strings.colorSaturation}, ${strings.colorBrightness}',
                child: GestureDetector(
                  key: const ValueKey('color-picker-spectrum'),
                  onPanDown: (details) => _updateFromPosition(
                    details.localPosition,
                    Size(squareSize, squareSize),
                  ),
                  onPanUpdate: (details) => _updateFromPosition(
                    details.localPosition,
                    Size(squareSize, squareSize),
                  ),
                  child: SizedBox.square(
                    dimension: squareSize,
                    child: CustomPaint(
                      painter: _ColorSpectrumPainter(hue: _selected.hue),
                      child: LayoutBuilder(
                        builder: (context, constraints) {
                          final markerX =
                              _selected.saturation * constraints.maxWidth;
                          final markerY =
                              (1 - _selected.value) * constraints.maxHeight;
                          return Stack(
                            clipBehavior: Clip.none,
                            children: [
                              Positioned(
                                left: markerX - 11,
                                top: markerY - 11,
                                child: IgnorePointer(
                                  child: Container(
                                    width: 22,
                                    height: 22,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      border: Border.all(
                                        color: _selected.value < 0.5
                                            ? Colors.white
                                            : Colors.black,
                                        width: 3,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          );
                        },
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      strings.colorHue,
                      style: Theme.of(context).textTheme.labelLarge,
                    ),
                  ),
                  SizedBox(
                    width: squareSize * 0.72,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        Container(
                          height: 12,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(8),
                            gradient: const LinearGradient(
                              colors: [
                                Colors.red,
                                Colors.yellow,
                                Colors.green,
                                Colors.cyan,
                                Colors.blue,
                                Color(0xffff00ff),
                                Colors.red,
                              ],
                            ),
                          ),
                        ),
                        SliderTheme(
                          data: SliderTheme.of(context).copyWith(
                            trackHeight: 12,
                            activeTrackColor: Colors.transparent,
                            inactiveTrackColor: Colors.transparent,
                            thumbColor: HSVColor.fromAHSV(
                              1,
                              _selected.hue,
                              1,
                              1,
                            ).toColor(),
                          ),
                          child: Slider(
                            key: const ValueKey('color-picker-hue'),
                            min: 0,
                            max: 360,
                            value: _selected.hue,
                            semanticFormatterCallback: (_) => strings.colorHue,
                            onChanged: (hue) =>
                                _updateColor(_selected.withHue(hue)),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.xs),
              TextField(
                key: const ValueKey('color-picker-hex'),
                controller: _hex,
                decoration: InputDecoration(
                  labelText: 'HEX',
                  hintText: '#RRGGBB',
                  errorText: _hexIsValid ? null : '#RRGGBB or #AARRGGBB',
                  border: const OutlineInputBorder(),
                  isDense: true,
                ),
                onChanged: _updateFromHex,
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          key: const ValueKey('color-picker-cancel'),
          onPressed: () => Navigator.pop(context),
          child: Text(strings.cancel),
        ),
        FilledButton(
          key: const ValueKey('color-picker-save'),
          onPressed: _hexIsValid
              ? () => Navigator.pop(context, _color.toARGB32())
              : null,
          child: Text(strings.save),
        ),
      ],
    );
  }

  void _updateFromPosition(Offset position, Size size) {
    final saturation = (position.dx / size.width).clamp(0.0, 1.0);
    final value = (1 - position.dy / size.height).clamp(0.0, 1.0);
    _updateColor(_selected.withSaturation(saturation).withValue(value));
  }
}

class _ColorSpectrumPainter extends CustomPainter {
  const _ColorSpectrumPainter({required this.hue});

  final double hue;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          colors: [Colors.white, HSVColor.fromAHSV(1, hue, 1, 1).toColor()],
        ).createShader(rect),
    );
    canvas.drawRect(
      rect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Colors.transparent, Colors.black],
        ).createShader(rect),
    );
  }

  @override
  bool shouldRepaint(_ColorSpectrumPainter oldDelegate) =>
      hue != oldDelegate.hue;
}
