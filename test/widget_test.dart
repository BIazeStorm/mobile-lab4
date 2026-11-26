import 'package:flutter_test/flutter_test.dart';
import 'package:lab4/main.dart';

void main() {
  testWidgets('Wordle app smoke test', (WidgetTester tester) async {
    await tester.pumpWidget(const WordleApp());
    expect(find.text('СЛІВЦЕ'), findsOneWidget);
  });
}