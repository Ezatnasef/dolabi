import 'package:dolabi/core/services/clothing_classifier.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const postprocessor = ClothingPostprocessor();
  const labels = [
    'tops',
    'bottoms',
    'dresses',
    'outerwear',
    'shoes',
    'accessories',
  ];

  test('asks for manual review when bottoms and dresses are close', () {
    final prediction = postprocessor.resolveBottomDressAmbiguity(
      labels: labels,
      probabilities: [0.03, 0.38, 0.34, 0.05, 0.05, 0.15],
    );

    expect(prediction, isNull);
  });

  test('preserves a clear dress prediction over bottoms', () {
    final prediction = postprocessor.resolveBottomDressAmbiguity(
      labels: labels,
      probabilities: [0.03, 0.08, 0.72, 0.05, 0.04, 0.08],
    );

    expect(prediction, 'dresses');
  });

  test('does not alter predictions unrelated to bottoms and dresses', () {
    final prediction = postprocessor.resolveBottomDressAmbiguity(
      labels: labels,
      probabilities: [0.04, 0.10, 0.08, 0.08, 0.12, 0.58],
    );

    expect(prediction, 'accessories');
  });

  test('rejects mismatched label counts and non-finite outputs', () {
    expect(
      postprocessor.resolveBottomDressAmbiguity(
        labels: labels,
        probabilities: [0.5],
      ),
      isNull,
    );
    expect(
      postprocessor.resolveBottomDressAmbiguity(
        labels: labels,
        probabilities: [0.03, 0.08, double.nan, 0.05, 0.04, 0.08],
      ),
      isNull,
    );
  });
}
