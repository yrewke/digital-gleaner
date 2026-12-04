import 'package:flutter/material.dart';
import 'package:gleaner_core/gleaner_core.dart';
import 'package:gleaner_ui/gleaner_ui.dart';

const videoRoute = '/video';

final gleanerRoutes = <String, WidgetBuilder>{
  '/': (context) => _hasServices(context)
      ? const HomeScreen()
      : const _PlaceholderScreen('name'),
  videoRoute: (context) => switch (ModalRoute.settingsOf(context)?.arguments) {
    VideoSummary video => VideoScreen(video: video),
    String url when _hasServices(context) => _ShareRoute(url),
    _ => const _PlaceholderScreen('s3'),
  },
  '/collection': (context) =>
      switch (ModalRoute.settingsOf(context)?.arguments) {
        CollectionPage page when _hasServices(context) => CollectionScreen(
          page: page,
        ),
        _ => const _PlaceholderScreen('col'),
      },
  '/queue': (context) => _hasServices(context)
      ? const QueueScreen()
      : const _PlaceholderScreen('fq'),
  '/result': (_) => const _PlaceholderScreen('s4'),
  '/settings': (_) => const _PlaceholderScreen('settings'),
  '/about': (_) => const _PlaceholderScreen('about'),
  '/advanced': (_) => const _PlaceholderScreen('adv'),
};

bool _hasServices(BuildContext context) =>
    context.getInheritedWidgetOfExactType<GleanerScope>() != null;

class _ShareRoute extends StatefulWidget {
  const _ShareRoute(this.url);

  final String url;

  @override
  State<_ShareRoute> createState() => _ShareRouteState();
}

class _ShareRouteState extends State<_ShareRoute> {
  @override
  void initState() {
    super.initState();
    // Share intake already sends text links to this named route.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final route = ModalRoute.of(context)!;
      final navigator = Navigator.of(context);
      final colors = GTokens.of(context);
      final url = widget.url;
      navigator.removeRoute(route);
      showModalBottomSheet<void>(
        context: navigator.context,
        routeSettings: route.settings,
        isScrollControlled: true,
        useSafeArea: true,
        backgroundColor: Colors.transparent,
        barrierColor: colors.bg.withValues(alpha: .64),
        builder: (_) => ShareSheet(url: url),
      );
    });
  }

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}

class _PlaceholderScreen extends StatelessWidget {
  const _PlaceholderScreen(this.titleKey);

  final String titleKey;

  @override
  Widget build(BuildContext context) =>
      Scaffold(appBar: AppBar(title: Text(GStrings.of(context).t(titleKey))));
}
