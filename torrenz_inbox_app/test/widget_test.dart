import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:torrenz_inbox_app/main.dart';

void main() {
  testWidgets('TorrenzInboxApp smoke test', (WidgetTester tester) async {
    await tester.pumpWidget(const ProviderScope(child: TorrenzInboxApp()));
    expect(find.byType(TorrenzInboxApp), findsOneWidget);
  });
}
