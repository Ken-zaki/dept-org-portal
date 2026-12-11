import 'package:dept_org_portal/models/campus_post.dart';
import 'package:dept_org_portal/services/text_similarity.dart';
import 'package:flutter_test/flutter_test.dart';

CampusPost _post(String id, String title, String description) => CampusPost(
  id: id,
  orgCode: 'JPCS',
  orgFullName: 'Junior Philippine Computer Society',
  title: title,
  category: 'Events',
  fullDate: 'December 10, 2026',
  timeRange: '9:00 AM - 12:00 PM',
  location: 'CICS Auditorium',
  description: description,
  pointPersonName: 'Officer',
  pointPersonRole: 'JPCS Officer',
  pointPersonEmail: 'officer@example.com',
);

void main() {
  final shirtPost = _post(
    'shirt',
    'JPCS Shirt Pre-order',
    'Order the official department shirt and choose a size.',
  );
  final membershipPost = _post(
    'membership',
    'Annual membership fee collection',
    'Submit your organization dues using the payment form.',
  );
  final unrelatedPost = _post(
    'workshop',
    'Python basics workshop',
    'Learn programming fundamentals in a beginner session.',
  );

  test(
    'character 3-grams find a shirt post from the typo-like query tshirt',
    () {
      final index = SimilarityIndex.build([
        unrelatedPost,
        membershipPost,
        shirtPost,
      ]);

      expect(index.search('tshirt').first.postId, 'shirt');
    },
  );

  test('membership search ranks fee posts above unrelated posts', () {
    final index = SimilarityIndex.build([unrelatedPost, membershipPost]);

    final results = index.search('membership');

    expect(results.first.postId, 'membership');
    expect(results.first.score, greaterThan(results.last.score));
  });

  test(
    'reworded duplicate passes threshold but unrelated same-org post does not',
    () {
      final existingPost = _post(
        'existing',
        'ACCESS membership fee deadline',
        'Submit your membership fee payment through the organization form '
            'before Friday to keep your student membership active.',
      );
      const rewordedCopy =
          'ACCESS membership dues are due Friday. Pay the organization fee '
          'through the form to keep your student membership active.';

      final duplicateIndex = SimilarityIndex.build([existingPost]);
      final unrelatedIndex = SimilarityIndex.build([unrelatedPost]);
      expect(
        duplicateIndex.mostSimilar(rewordedCopy)!.score,
        greaterThanOrEqualTo(DUPLICATE_THRESHOLD),
      );
      expect(
        unrelatedIndex.mostSimilar(rewordedCopy)!.score,
        lessThan(DUPLICATE_THRESHOLD),
      );
    },
  );

  test('an edited post is excluded from its own duplicate check', () {
    final index = SimilarityIndex.build([shirtPost]);

    expect(
      index.mostSimilar(
        '${shirtPost.title} ${shirtPost.description}',
        excludeId: shirtPost.id,
      ),
      isNull,
    );
  });

  test('empty query returns posts in their original order', () {
    final index = SimilarityIndex.build([
      unrelatedPost,
      membershipPost,
      shirtPost,
    ]);

    expect(index.search('').map((result) => result.postId), [
      'workshop',
      'membership',
      'shirt',
    ]);
  });
}
