import 'package:dept_org_portal/screens/create_post_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    const sharedPreferencesChannel = MethodChannel(
      'plugins.flutter.io/shared_preferences',
    );
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          sharedPreferencesChannel,
          (call) async => <String, Object>{},
        );
    await Supabase.initialize(
      url: 'http://localhost:54321',
      publishableKey: 'category-suggestion-widget-test',
    );
  });

  testWidgets('merch draft selects the Merch category', (tester) async {
    const title = 'Official Department Shirt Pre-order';
    const description =
        'Order the official CICS department shirt in your size. '
        'Pre-order the navy and gold merch and pay before claiming day.';

    await tester.pumpWidget(
      const MaterialApp(home: CreatePostScreen(orgCode: 'JPCS')),
    );

    await tester.enterText(find.byType(TextFormField).at(0), title);
    await tester.enterText(find.byType(TextFormField).at(1), description);
    await tester.pump(const Duration(milliseconds: 600));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 100)),
    );
    await tester.pumpAndSettle();

    final selectedMerchChip = find.byWidgetPredicate(
      (widget) =>
          widget is ChoiceChip &&
          widget.selected &&
          widget.label is Text &&
          (widget.label as Text).data == 'Merch',
    );
    expect(selectedMerchChip, findsOneWidget);
    expect(find.textContaining('AI suggested: Merch'), findsOneWidget);
  });
}
