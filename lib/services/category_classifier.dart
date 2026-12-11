import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'text_similarity.dart';

class CategoryClassifier {
  CategoryClassifier._({
    required this.labels,
    required this.vocabulary,
    required this.idf,
    required this.coefficients,
    required this.intercept,
  });

  static const _modelAsset = 'assets/models/category_model.json';
  static Future<CategoryClassifier?>? _loading;

  final List<String> labels;
  final Map<String, int> vocabulary;
  final List<double> idf;
  final List<List<double>> coefficients;
  final List<double> intercept;

  static List<String> normalize(String text) => SimilarityIndex.normalize(text);

  static Future<Map<String, dynamic>?> predict(String text) async {
    final tokens = normalize(text);
    if (tokens.length < 3) return null;

    try {
      final classifier = await (_loading ??= _load());
      return classifier?._predict(tokens);
    } catch (error) {
      if (kDebugMode) {
        debugPrint('[Category] prediction error: $error');
      }
      return null;
    }
  }

  static Future<CategoryClassifier?> _load() async {
    try {
      final source = await rootBundle.loadString(_modelAsset);
      final json = jsonDecode(source) as Map<String, dynamic>;
      final labels = (json['labels'] as List<dynamic>).cast<String>();
      final vocabulary = (json['vocabulary'] as Map<String, dynamic>).map(
        (term, index) => MapEntry(term, index as int),
      );
      final idf = (json['idf'] as List<dynamic>)
          .map((value) => (value as num).toDouble())
          .toList(growable: false);
      final coefficients = (json['coef'] as List<dynamic>)
          .map(
            (row) => (row as List<dynamic>)
                .map((value) => (value as num).toDouble())
                .toList(growable: false),
          )
          .toList(growable: false);
      final intercept = (json['intercept'] as List<dynamic>)
          .map((value) => (value as num).toDouble())
          .toList(growable: false);

      if (labels.isEmpty ||
          coefficients.length != labels.length ||
          intercept.length != labels.length ||
          coefficients.any((row) => row.length != idf.length) ||
          vocabulary.values.any((index) => index < 0 || index >= idf.length)) {
        _loading = null;
        if (kDebugMode) debugPrint('[Category] model loaded: false');
        return null;
      }

      if (kDebugMode) debugPrint('[Category] model loaded: true');
      return CategoryClassifier._(
        labels: labels,
        vocabulary: vocabulary,
        idf: idf,
        coefficients: coefficients,
        intercept: intercept,
      );
    } catch (error) {
      _loading = null;
      if (kDebugMode) {
        debugPrint('[Category] model loaded: false');
        debugPrint('[Category] model load error: $error');
      }
      return null;
    }
  }

  Map<String, dynamic> _predict(List<String> tokens) {
    final termCounts = <int, int>{};
    for (final token in tokens) {
      final index = vocabulary[token];
      if (index != null) {
        termCounts.update(index, (count) => count + 1, ifAbsent: () => 1);
      }
    }

    final tfidf = <int, double>{};
    var squaredNorm = 0.0;
    for (final entry in termCounts.entries) {
      final weight = entry.value * idf[entry.key];
      tfidf[entry.key] = weight;
      squaredNorm += weight * weight;
    }
    final norm = math.sqrt(squaredNorm);
    if (norm > 0) {
      for (final index in tfidf.keys.toList(growable: false)) {
        tfidf[index] = tfidf[index]! / norm;
      }
    }

    final scores = <double>[];
    for (var labelIndex = 0; labelIndex < labels.length; labelIndex++) {
      var score = intercept[labelIndex];
      for (final entry in tfidf.entries) {
        score += coefficients[labelIndex][entry.key] * entry.value;
      }
      scores.add(score);
    }

    final maxScore = scores.reduce(
      (left, right) => left > right ? left : right,
    );
    final exponentials = scores
        .map((score) => math.exp(score - maxScore))
        .toList(growable: false);
    final total = exponentials.fold<double>(0, (sum, value) => sum + value);
    final probabilities = exponentials
        .map((value) => value / total)
        .toList(growable: false);

    var bestIndex = 0;
    for (var index = 1; index < probabilities.length; index++) {
      if (probabilities[index] > probabilities[bestIndex]) {
        bestIndex = index;
      }
    }
    return {
      'label': labels[bestIndex],
      'confidence': probabilities[bestIndex],
      'probabilities': {
        for (var index = 0; index < labels.length; index++)
          labels[index]: probabilities[index],
      },
    };
  }
}
