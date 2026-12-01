import '../../shared/models/models.dart';

abstract interface class TryOnService {
  bool get isAvailable;

  Future<String?> generatePreview({
    required String personImage,
    required List<ClothingItem> items,
  });
}

class UnconfiguredTryOnService implements TryOnService {
  @override
  bool get isAvailable => false;

  @override
  @override
  Future<String?> generatePreview({
    required String personImage,
    required List<ClothingItem> items,
  }) async {
    return null;
  }
}
