import 'dart:math' as math;

import '../models/campus_post.dart';

/// Synthetic calibration from `cics-hub-ai/src/eval_similarity.py`.
/// Re-tune with representative real posts before changing this threshold.
// ignore: constant_identifier_names
const double DUPLICATE_THRESHOLD = 0.50;

class SimilarityResult {
  const SimilarityResult({required this.postId, required this.score});

  final String postId;
  final double score;
}

class SimilarityIndex {
  SimilarityIndex.build(List<CampusPost> posts)
    : _posts = List<CampusPost>.unmodifiable(posts) {
    final documentFrequencies = <String, int>{};
    final termCounts = <Map<String, int>>[];

    for (final post in _posts) {
      final counts = _countFeatures('${post.title} ${post.description}');
      termCounts.add(counts);
      for (final feature in counts.keys) {
        documentFrequencies.update(
          feature,
          (frequency) => frequency + 1,
          ifAbsent: () => 1,
        );
      }
    }

    final documentCount = _posts.length;
    _idf = {
      for (final entry in documentFrequencies.entries)
        entry.key: math.log((1 + documentCount) / (1 + entry.value)) + 1,
    };

    _vectors = [for (final counts in termCounts) _weightedVector(counts)];
    _postIndices = {
      for (var index = 0; index < _posts.length; index++)
        _posts[index].id: index,
    };

    _postings = {};
    for (var index = 0; index < _vectors.length; index++) {
      for (final entry in _vectors[index].entries) {
        _postings.putIfAbsent(entry.key, () => <int, double>{})[index] =
            entry.value;
      }
    }
  }

  final List<CampusPost> _posts;
  late final Map<String, double> _idf;
  late final List<Map<String, double>> _vectors;
  late final Map<String, int> _postIndices;
  late final Map<String, Map<int, double>> _postings;

  static List<String> normalize(String text) {
    var normalized = text.toLowerCase();
    normalized = normalized.replaceAll(RegExp(r'https?://\S+|www\.\S+'), ' ');
    normalized = normalized.replaceAll(RegExp(r'[^a-z0-9\s]'), ' ');
    normalized = normalized.replaceAll(RegExp(r'\s+'), ' ').trim();
    if (normalized.isEmpty) return const [];
    return normalized
        .split(' ')
        .where((token) => token.length >= 2)
        .toList(growable: false);
  }

  Map<String, double> vectorize(String text) =>
      _weightedVector(_countFeatures(text));

  List<SimilarityResult> search(String query) {
    final queryVector = vectorize(query);
    final scores = List<double>.filled(_posts.length, 0);

    for (final feature in queryVector.entries) {
      final posting = _postings[feature.key];
      if (posting == null) continue;
      for (final entry in posting.entries) {
        scores[entry.key] += feature.value * entry.value;
      }
    }

    final results = [
      for (var index = 0; index < _posts.length; index++)
        SimilarityResult(postId: _posts[index].id, score: scores[index]),
    ];
    results.sort((left, right) {
      final scoreOrder = right.score.compareTo(left.score);
      if (scoreOrder != 0) return scoreOrder;
      return _postIndices[left.postId]!.compareTo(_postIndices[right.postId]!);
    });
    return results;
  }

  SimilarityResult? mostSimilar(String text, {String? excludeId}) {
    final vector = vectorize(text);
    SimilarityResult? best;
    for (var index = 0; index < _posts.length; index++) {
      final post = _posts[index];
      if (post.id == excludeId) continue;
      final score = _dotProduct(vector, _vectors[index]);
      if (best == null || score > best.score) {
        best = SimilarityResult(postId: post.id, score: score);
      }
    }
    return best;
  }

  Map<String, int> _countFeatures(String text) {
    final counts = <String, int>{};
    for (final token in normalize(text)) {
      counts.update('w:$token', (count) => count + 1, ifAbsent: () => 1);
      final padded = ' $token ';
      for (var start = 0; start + 3 <= padded.length; start++) {
        final gram = padded.substring(start, start + 3);
        counts.update('c:$gram', (count) => count + 1, ifAbsent: () => 1);
      }
    }
    return counts;
  }

  Map<String, double> _weightedVector(Map<String, int> counts) {
    final vector = <String, double>{};
    var squaredNorm = 0.0;
    for (final entry in counts.entries) {
      final weight = entry.value.toDouble() * (_idf[entry.key] ?? 0);
      if (weight == 0) continue;
      vector[entry.key] = weight;
      squaredNorm += weight * weight;
    }
    if (squaredNorm == 0) return vector;

    final norm = math.sqrt(squaredNorm);
    for (final feature in vector.keys.toList(growable: false)) {
      vector[feature] = vector[feature]! / norm;
    }
    return vector;
  }

  static double _dotProduct(
    Map<String, double> left,
    Map<String, double> right,
  ) {
    final smaller = left.length <= right.length ? left : right;
    final larger = identical(smaller, left) ? right : left;
    var score = 0.0;
    for (final entry in smaller.entries) {
      score += entry.value * (larger[entry.key] ?? 0);
    }
    return score;
  }
}
