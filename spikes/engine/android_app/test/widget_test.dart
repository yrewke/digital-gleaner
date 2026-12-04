import 'package:engine_spike/main.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('spike page shows the run button', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: SpikePage()));
    expect(find.text('Run all'), findsOneWidget);
  });
}
