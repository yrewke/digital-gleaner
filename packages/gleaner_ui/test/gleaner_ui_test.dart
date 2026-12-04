import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gleaner_ui/gleaner_ui.dart';

void main() {
  testWidgets('displays the app name', (tester) async {
    await tester.pumpWidget(
      const Directionality(
        textDirection: TextDirection.ltr,
        child: GleanerPlaceholder(),
      ),
    );

    expect(find.text('Digital Gleaner'), findsOneWidget);
  });
}
