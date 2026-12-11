import 'dart:convert';
import 'dart:io';

import 'package:dept_org_portal/services/category_classifier.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/services.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('normalization removes URLs and one-character tokens', () {
    expect(
      CategoryClassifier.normalize(
        'A / Beta https://example.com x & CICS 2026!',
      ),
      ['beta', 'cics', '2026'],
    );
  });

  test('Dart predictions match the Python golden predictions', () async {
    final modelSource = await rootBundle.loadString(
      'assets/models/category_model.json',
    );
    expect(jsonDecode(modelSource), isA<Map<String, dynamic>>());
    final golden = jsonDecode(
      await File('test/golden_predictions.json').readAsString(),
    ) as Map<String, dynamic>;
    final predictions = golden['predictions'] as List<dynamic>;

    for (final item in predictions) {
      final example = item as Map<String, dynamic>;
      final result = await CategoryClassifier.predict(
        example['text'] as String,
      );

      expect(result, isNotNull);
      expect(result!['label'], example['label']);
      final expectedProbabilities =
          example['probabilities'] as Map<String, dynamic>;
      final actualProbabilities =
          result['probabilities'] as Map<String, dynamic>;
      expect(
        actualProbabilities.keys.toSet(),
        expectedProbabilities.keys.toSet(),
      );
      for (final label in expectedProbabilities.keys) {
        expect(
          actualProbabilities[label] as double,
          closeTo((expectedProbabilities[label] as num).toDouble(), 1e-4),
          reason:
              'Probability mismatch for $label with text: ${example['text']}',
        );
      }
    }
  });

  test('short text does not produce a category prediction', () async {
    expect(await CategoryClassifier.predict('AI post'), isNull);
  });
}
