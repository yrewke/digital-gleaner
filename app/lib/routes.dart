import 'package:flutter/material.dart';
import 'package:gleaner_ui/gleaner_ui.dart';

const videoRoute = '/video';

final gleanerRoutes = <String, WidgetBuilder>{
  '/': (_) => const HomeScreen(),
  videoRoute: (_) => const _PlaceholderScreen('s3'),
  '/collection': (_) => const _PlaceholderScreen('col'),
  '/queue': (_) => const _PlaceholderScreen('fq'),
  '/result': (_) => const _PlaceholderScreen('s4'),
  '/settings': (_) => const _PlaceholderScreen('settings'),
  '/about': (_) => const _PlaceholderScreen('about'),
  '/advanced': (_) => const _PlaceholderScreen('adv'),
};

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) =>
      Scaffold(body: Center(child: Text(GStrings.of(context).t('name'))));
}

class _PlaceholderScreen extends StatelessWidget {
  const _PlaceholderScreen(this.titleKey);

  final String titleKey;

  @override
  Widget build(BuildContext context) =>
      Scaffold(appBar: AppBar(title: Text(GStrings.of(context).t(titleKey))));
}
