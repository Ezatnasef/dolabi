import 'dart:convert';

enum ClothingCategory {
  tops,
  bottoms,
  dresses,
  outerwear,
  shoes,
  bags,
  accessories,
}

enum Occasion {
  casual,
  university,
  work,
  business,
  formal,
  wedding,
  sport,
  party,
  date,
  travel,
  prayer,
  dinner,
  familyGathering,
  interview,
  graduation,
}

enum RecommendationLocation {
  universityCampus,
  office,
  restaurant,
  cafe,
  shoppingMall,
  weddingHall,
  beach,
  gym,
  home,
  outdoorEvent,
  travelDestination,
  conferenceVenue,
  school,
  hospital,
}

enum OutfitEnvironment { indoor, outdoor, both }

class RecommendationContext {
  const RecommendationContext({
    this.location,
    this.environment = OutfitEnvironment.both,
  });

  final RecommendationLocation? location;
  final OutfitEnvironment environment;
}

enum Season { spring, summer, autumn, winter }

enum ThemeChoice { system, light, dark }

enum TemperatureUnit { celsius, fahrenheit }

class ClothingTags {
  const ClothingTags({
    required this.category,
    required this.color,
    required this.seasons,
    required this.styles,
    required this.material,
    this.confidence = 1,
    this.colorValue,
  });

  final ClothingCategory category;
  final String color;
  final List<Season> seasons;
  final List<String> styles;
  final String material;
  final double confidence;
  final int? colorValue;
}

class ClothingItem {
  const ClothingItem({
    required this.id,
    required this.name,
    required this.category,
    required this.color,
    required this.colorValue,
    required this.seasons,
    required this.styles,
    required this.material,
    required this.createdAt,
    this.brand,
    this.notes,
    this.photoPath,
    this.price,
    this.timesWorn = 0,
    this.lastWornAt,
    this.isFavorite = false,
    this.inLaundry = false,
    this.laundryStartedAt,
    this.expectedAvailableAt,
  });

  final int id;
  final String name;
  final ClothingCategory category;
  final String color;
  final int colorValue;
  final List<Season> seasons;
  final List<String> styles;
  final String material;
  final DateTime createdAt;
  final String? brand;
  final String? notes;
  final String? photoPath;
  final double? price;
  final int timesWorn;
  final DateTime? lastWornAt;
  final bool isFavorite;
  final bool inLaundry;
  final DateTime? laundryStartedAt;
  final DateTime? expectedAvailableAt;

  bool get isAvailable => !inLaundry;

  bool get laundryTimeExpired =>
      inLaundry &&
      expectedAvailableAt != null &&
      !expectedAvailableAt!.isAfter(DateTime.now().toUtc());

  ClothingItem copyWith({
    int? id,
    String? name,
    ClothingCategory? category,
    String? color,
    int? colorValue,
    List<Season>? seasons,
    List<String>? styles,
    String? material,
    String? brand,
    String? notes,
    String? photoPath,
    double? price,
    int? timesWorn,
    DateTime? lastWornAt,
    bool? isFavorite,
    bool? inLaundry,
    DateTime? laundryStartedAt,
    DateTime? expectedAvailableAt,
    bool clearLaundry = false,
  }) => ClothingItem(
    id: id ?? this.id,
    name: name ?? this.name,
    category: category ?? this.category,
    color: color ?? this.color,
    colorValue: colorValue ?? this.colorValue,
    seasons: seasons ?? this.seasons,
    styles: styles ?? this.styles,
    material: material ?? this.material,
    createdAt: createdAt,
    brand: brand ?? this.brand,
    notes: notes ?? this.notes,
    photoPath: photoPath ?? this.photoPath,
    price: price ?? this.price,
    timesWorn: timesWorn ?? this.timesWorn,
    lastWornAt: lastWornAt ?? this.lastWornAt,
    isFavorite: isFavorite ?? this.isFavorite,
    inLaundry: inLaundry ?? this.inLaundry,
    laundryStartedAt: clearLaundry
        ? null
        : (laundryStartedAt ?? this.laundryStartedAt),
    expectedAvailableAt: clearLaundry
        ? null
        : (expectedAvailableAt ?? this.expectedAvailableAt),
  );

  Map<String, Object?> toDatabase() => {
    'id': id == 0 ? null : id,
    'name': name,
    'category': category.name,
    'color': color,
    'color_value': colorValue,
    'seasons': jsonEncode(seasons.map((value) => value.name).toList()),
    'styles': jsonEncode(styles),
    'material': material,
    'brand': brand,
    'notes': notes,
    'photo_path': photoPath,
    'price': price,
    'times_worn': timesWorn,
    'last_worn_at': lastWornAt?.millisecondsSinceEpoch,
    'is_favorite': isFavorite ? 1 : 0,
    'in_laundry': inLaundry ? 1 : 0,
    'laundry_started_at': laundryStartedAt?.toUtc().millisecondsSinceEpoch,
    'expected_available_at': expectedAvailableAt
        ?.toUtc()
        .millisecondsSinceEpoch,
    'created_at': createdAt.millisecondsSinceEpoch,
  };

  factory ClothingItem.fromDatabase(Map<String, Object?> row) => ClothingItem(
    id: row['id']! as int,
    name: row['name']! as String,
    category: ClothingCategory.values.byName(row['category']! as String),
    color: row['color']! as String,
    colorValue: row['color_value']! as int,
    seasons: (jsonDecode(row['seasons']! as String) as List<Object?>)
        .map((value) => Season.values.byName(value! as String))
        .toList(),
    styles: (jsonDecode(row['styles']! as String) as List<Object?>)
        .cast<String>(),
    material: row['material']! as String,
    brand: row['brand'] as String?,
    notes: row['notes'] as String?,
    photoPath: row['photo_path'] as String?,
    price: (row['price'] as num?)?.toDouble(),
    timesWorn: row['times_worn']! as int,
    lastWornAt: row['last_worn_at'] == null
        ? null
        : DateTime.fromMillisecondsSinceEpoch(row['last_worn_at']! as int),
    isFavorite: row['is_favorite']! == 1,
    inLaundry: row['in_laundry']! == 1,
    laundryStartedAt: row['laundry_started_at'] == null
        ? null
        : DateTime.fromMillisecondsSinceEpoch(
            row['laundry_started_at']! as int,
            isUtc: true,
          ).toLocal(),
    expectedAvailableAt: row['expected_available_at'] == null
        ? null
        : DateTime.fromMillisecondsSinceEpoch(
            row['expected_available_at']! as int,
            isUtc: true,
          ).toLocal(),
    createdAt: DateTime.fromMillisecondsSinceEpoch(row['created_at']! as int),
  );
}

class OutfitItem {
  const OutfitItem({
    required this.outfitId,
    required this.clothingItemId,
    required this.slot,
  });

  final int outfitId;
  final int clothingItemId;
  final String slot;
}

class Outfit {
  const Outfit({
    required this.id,
    required this.name,
    required this.itemIds,
    required this.occasion,
    required this.season,
    required this.reason,
    required this.createdAt,
  });

  final int id;
  final String name;
  final List<int> itemIds;
  final Occasion occasion;
  final Season season;
  final String reason;
  final DateTime createdAt;

  Map<String, Object?> toDatabase() => {
    'id': id == 0 ? null : id,
    'name': name,
    'occasion': occasion.name,
    'season': season.name,
    'reason': reason,
    'created_at': createdAt.millisecondsSinceEpoch,
  };

  factory Outfit.fromDatabase(
    Map<String, Object?> row, {
    required List<int> itemIds,
  }) => Outfit(
    id: row['id']! as int,
    name: row['name']! as String,
    itemIds: itemIds,
    occasion: Occasion.values.byName(row['occasion']! as String),
    season: Season.values.byName(row['season']! as String),
    reason: row['reason']! as String,
    createdAt: DateTime.fromMillisecondsSinceEpoch(row['created_at']! as int),
  );
}

class PlannedOutfit {
  const PlannedOutfit({
    required this.id,
    required this.outfitId,
    required this.date,
    this.notificationId,
  });

  final int id;
  final int outfitId;
  final DateTime date;
  final int? notificationId;
}

class UserProfile {
  const UserProfile({
    this.name = '',
    this.gender = '',
    this.city = '',
    this.stylePreferences = const [],
    this.personPhotoPath,
  });

  final String name;
  final String gender;
  final String city;
  final List<String> stylePreferences;
  final String? personPhotoPath;
}

class AppSettings {
  const AppSettings({
    this.theme = ThemeChoice.system,
    this.localeCode = '',
    this.temperatureUnit = TemperatureUnit.celsius,
    this.notificationsEnabled = true,
  });

  final ThemeChoice theme;
  final String localeCode;
  final TemperatureUnit temperatureUnit;
  final bool notificationsEnabled;
}

class ForecastDay {
  const ForecastDay({
    required this.date,
    required this.temperature,
    required this.condition,
  });

  final DateTime date;
  final double temperature;
  final String condition;
}

class WeatherInfo {
  const WeatherInfo({
    required this.city,
    required this.temperature,
    required this.feelsLike,
    required this.condition,
    required this.windSpeed,
    required this.forecast,
  });

  final String city;
  final double temperature;
  final double feelsLike;
  final String condition;
  final double windSpeed;
  final List<ForecastDay> forecast;
}
