# CICS Hub AI features

This fork adds three on-device text features:

- **Category Suggestion:** a TF-IDF + Logistic Regression classifier suggests
  Events, Merch, Membership Fee, or Educational while an officer writes.
- **Smart Search:** the feed combines its original substring results with
  runtime TF-IDF/cosine matches.
- **Duplicate Detection:** before publishing, the app compares the draft with
  non-archived posts from the same organization and offers Review or Publish
  anyway.

## App files

- `assets/models/category_model.json` — exported classifier model.
- `lib/services/category_classifier.dart` — loads and evaluates the model.
- `lib/services/text_similarity.dart` — shared normalization, sparse TF-IDF
  vectors, cosine search, and the duplicate threshold.
- `lib/main.dart` — feed search and runtime index.
- `lib/screens/create_post_screen.dart` — category suggestion and duplicate
  review flow.
- `test/golden_predictions.json` and `test/category_classifier_test.dart` —
  classifier parity coverage.
- `test/text_similarity_test.dart` — search and duplicate coverage.
- `pubspec.yaml` — registers the classifier model asset.

## Tests

From the repository root:

```powershell
flutter test test/category_classifier_test.dart test/text_similarity_test.dart
```

AI project documentation and evaluation: **[PLACEHOLDER: cics-hub-ai repository URL]**
