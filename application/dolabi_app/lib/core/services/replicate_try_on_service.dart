import '../../shared/models/models.dart';
import 'try_on_service.dart';

class ReplicateTryOnService implements TryOnService {
  const ReplicateTryOnService();

  @override
  bool get isAvailable => false;

  @override
  Future<String?> generatePreview({
    required String personImage,
    required List<ClothingItem> items,
  }) async {
    throw StateError(
      'Paid Replicate inference is disabled. Use the manual Kaggle workflow.',
    );
  }
}
