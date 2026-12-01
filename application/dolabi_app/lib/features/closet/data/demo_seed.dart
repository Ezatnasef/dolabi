import '../../../shared/models/models.dart';
import 'wardrobe_repository.dart';

Future<void> seedDemoData(WardrobeRepository repository) async {
  if ((await repository.getItems()).isNotEmpty) return;

  final now = DateTime.now();
  final pieces = <ClothingItem>[
    _piece('Linen shirt', ClothingCategory.tops, 'Ivory', 0xFFEDE7D8, [
      'casual',
      'smart',
    ], 'Linen'),
    _piece('Everyday tee', ClothingCategory.tops, 'Sage', 0xFFADC5B1, [
      'casual',
    ], 'Cotton'),
    _piece('Relaxed blazer', ClothingCategory.outerwear, 'Sand', 0xFFC9B89E, [
      'smart',
    ], 'Linen blend'),
    _piece('Wide-leg trousers', ClothingCategory.bottoms, 'Ink', 0xFF343744, [
      'smart',
      'casual',
    ], 'Cotton'),
    _piece('Straight jeans', ClothingCategory.bottoms, 'Denim', 0xFF657D9D, [
      'casual',
      'streetwear',
    ], 'Denim'),
    _piece('Soft knit dress', ClothingCategory.dresses, 'Rose', 0xFFDAB8B6, [
      'casual',
      'modest',
    ], 'Cotton knit'),
    _piece('Classic sneakers', ClothingCategory.shoes, 'White', 0xFFE1E0DA, [
      'casual',
      'sporty',
    ], 'Canvas'),
    _piece('Leather loafers', ClothingCategory.shoes, 'Chestnut', 0xFF80604D, [
      'smart',
    ], 'Leather'),
    _piece('Crossbody bag', ClothingCategory.bags, 'Olive', 0xFF777B59, [
      'casual',
    ], 'Vegan leather'),
    _piece('Light trench', ClothingCategory.outerwear, 'Camel', 0xFFC5A27E, [
      'smart',
      'modest',
    ], 'Cotton'),
    _piece(
      'Everyday scarf',
      ClothingCategory.accessories,
      'Lilac',
      0xFFB7A9CE,
      ['modest', 'casual'],
      'Viscose',
    ),
    _piece('Striped shirt', ClothingCategory.tops, 'Blue', 0xFF849EB7, [
      'casual',
      'smart',
    ], 'Cotton'),
  ];

  final ids = <int>[];
  for (var index = 0; index < pieces.length; index++) {
    final piece = pieces[index];
    ids.add(
      await repository.saveItem(
        ClothingItem(
          id: 0,
          name: piece.name,
          category: piece.category,
          color: piece.color,
          colorValue: piece.colorValue,
          seasons: piece.seasons,
          styles: piece.styles,
          material: piece.material,
          createdAt: now.subtract(Duration(days: index * 2)),
          timesWorn: index % 4,
          isFavorite: index == 0 || index == 6,
        ),
      ),
    );
  }

  await repository.saveOutfit(
    Outfit(
      id: 0,
      name: 'Soft Sunday',
      itemIds: [ids[0], ids[3], ids[6]],
      occasion: Occasion.casual,
      season: Season.spring,
      reason: 'Light layers for an easy day',
      createdAt: now,
    ),
  );
  await repository.saveOutfit(
    Outfit(
      id: 0,
      name: 'City Polished',
      itemIds: [ids[2], ids[3], ids[7]],
      occasion: Occasion.work,
      season: Season.autumn,
      reason: 'A refined mix of relaxed tailoring',
      createdAt: now.subtract(const Duration(days: 1)),
    ),
  );
}

ClothingItem _piece(
  String name,
  ClothingCategory category,
  String color,
  int colorValue,
  List<String> styles,
  String material,
) => ClothingItem(
  id: 0,
  name: name,
  category: category,
  color: color,
  colorValue: colorValue,
  seasons: const [Season.spring, Season.autumn],
  styles: styles,
  material: material,
  createdAt: DateTime.now(),
);
