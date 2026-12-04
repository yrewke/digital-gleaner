import 'dart:async';

import 'package:digital_gleaner/main.dart';
import 'package:digital_gleaner/routes.dart';
import 'package:digital_gleaner/services.dart';
import 'package:digital_gleaner/share_intake.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gleaner_core/gleaner_core.dart';
import 'package:gleaner_core/testing.dart';
import 'package:gleaner_ui/gleaner_ui.dart';
import 'package:receive_sharing_intent/receive_sharing_intent.dart';

void main() {
  testWidgets('the shell starts in Arabic and updates to English', (
    tester,
  ) async {
    final services = await createServices(
      MemoryStore(),
      engine: FakeGleanerEngine(),
    );
    await tester.pumpWidget(DigitalGleanerApp(services: services));
    await tester.pumpAndSettle();

    final home = find.byType(HomeScreen);
    var context = tester.element(home);
    expect(GleanerScope.of(context), same(services));
    expect(services.engine, isA<FakeGleanerEngine>());
    expect(Localizations.localeOf(context), const Locale('ar'));
    expect(Directionality.of(context), TextDirection.rtl);
    expect(Theme.of(context).brightness, Brightness.dark);
    expect(find.text(GStrings.ar['name']!), findsOneWidget);

    await services.settings.update(
      services.settings.current.copyWith(
        locale: 'en',
        theme: ThemeChoice.light,
        fontMode: FontMode.pixel,
      ),
    );
    await tester.pumpAndSettle();

    context = tester.element(home);
    expect(Localizations.localeOf(context), const Locale('en'));
    expect(Directionality.of(context), TextDirection.ltr);
    expect(Theme.of(context).brightness, Brightness.light);
    expect(
      Theme.of(context).textTheme.bodyMedium!.fontFamily,
      'packages/gleaner_ui/DSLatin',
    );
    expect(find.text('Digital Gleaner'), findsOneWidget);
  });

  testWidgets('initial and later text shares open the video route', (
    tester,
  ) async {
    const initialUrl = 'https://youtu.be/dQw4w9WgXcQ';
    const laterUrl = 'https://www.youtube.com/watch?v=aqz-KE-bpKQ';
    final shares = StreamController<List<SharedMediaFile>>();
    final originalReceiver = ReceiveSharingIntent.instance;
    addTearDown(() => ReceiveSharingIntent.instance = originalReceiver);
    ReceiveSharingIntent.setMockValues(
      initialMedia: [
        SharedMediaFile(path: 'Watch $initialUrl!', type: SharedMediaType.text),
      ],
      mediaStream: shares.stream,
    );

    final navigator = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      MaterialApp(
        navigatorKey: navigator,
        routes: gleanerRoutes,
        builder: (context, child) =>
            ShareIntake(navigator: navigator, child: child!),
      ),
    );
    await tester.pumpAndSettle();

    final video = find.text('Video page');
    expect(ModalRoute.of(tester.element(video))!.settings.name, videoRoute);
    expect(
      ModalRoute.of(tester.element(video))!.settings.arguments,
      initialUrl,
    );

    shares.add([SharedMediaFile(path: laterUrl, type: SharedMediaType.url)]);
    await tester.pumpAndSettle();
    expect(ModalRoute.of(tester.element(video))!.settings.arguments, laterUrl);

    await tester.pumpWidget(const SizedBox.shrink());
    unawaited(shares.close()); // the plugin mock never cancels its source stream
  });
}
