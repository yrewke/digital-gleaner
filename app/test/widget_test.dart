import 'package:digital_gleaner/main.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('starts the app shell', (tester) async {
    await tester.pumpWidget(const DigitalGleanerApp());

    expect(find.text('Digital Gleaner'), findsOneWidget);
  });
}
