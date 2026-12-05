import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:gleaner_ui/gleaner_ui.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import 'prefs_store.dart';
import 'queue_lifecycle.dart';
import 'routes.dart';
import 'services.dart';
import 'share_intake.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final services = await createServices(PrefsStore());
  runApp(DigitalGleanerApp(services: services));
}

class DigitalGleanerApp extends StatefulWidget {
  const DigitalGleanerApp({
    super.key,
    required this.services,
    this.setWakelock,
    this.holdInBackground,
  });

  final GleanerServices services;

  /// Test hook; null uses the platform wakelock.
  final Future<void> Function({required bool enable})? setWakelock;

  /// Test hook; null holds the queue in the background on phones only.
  final bool? holdInBackground;

  @override
  State<DigitalGleanerApp> createState() => _DigitalGleanerAppState();
}

class _DigitalGleanerAppState extends State<DigitalGleanerApp> {
  final _navigator = GlobalKey<NavigatorState>();
  ({int count, Key key, String titleKey})? _queueCompletion;

  @override
  Widget build(BuildContext context) {
    final services = widget.services;
    return GleanerScope(
      services: services,
      child: QueueLifecycle(
        setWakelock: widget.setWakelock ?? WakelockPlus.toggle,
        holdInBackground: widget.holdInBackground,
        onCompleted: (count, {required collection}) => setState(() {
          _queueCompletion = (
            count: count,
            key: UniqueKey(),
            titleKey: collection
                ? 'achievement.collection'
                : 'achievement.queue',
          );
        }),
        child: StreamBuilder(
          stream: services.settings.changes,
          builder: (context, _) {
            final settings = services.settings.current;
            return MaterialApp(
              navigatorKey: _navigator,
              onGenerateTitle: (context) => GStrings.of(context).t('name'),
              debugShowCheckedModeBanner: false,
              theme: GleanerTheme.build(
                theme: settings.theme,
                fontMode: settings.fontMode,
              ),
              locale: Locale(settings.locale),
              supportedLocales: const [Locale('ar'), Locale('en')],
              localizationsDelegates: GlobalMaterialLocalizations.delegates,
              routes: gleanerRoutes,
              builder: (context, child) {
                final screen = Platform.isAndroid
                    ? ShareIntake(navigator: _navigator, child: child!)
                    : child!;
                final strings = GStrings.of(context);
                return Stack(
                  fit: StackFit.expand,
                  children: [
                    screen,
                    if (_queueCompletion case final completion?)
                      SafeArea(
                        child: Align(
                          alignment: Alignment.topCenter,
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 640),
                            child: GAchievementBanner(
                              key: completion.key,
                              title: strings.t(completion.titleKey),
                              label: strings.t('achievement.videos'),
                              count: completion.count,
                            ),
                          ),
                        ),
                      ),
                  ],
                );
              },
            );
          },
        ),
      ),
    );
  }
}
