import 'package:flutter/material.dart';
import 'package:gleaner_core/gleaner_core.dart';

import '../basket.dart';
import '../components/g_button.dart';
import '../components/g_sheet.dart';
import '../components/g_status_row.dart';
import '../scope.dart';
import '../strings.dart';
import 'video_screen.dart';

class ShareSheet extends StatefulWidget {
  const ShareSheet({super.key, required this.url});

  final String url;

  @override
  State<ShareSheet> createState() => _ShareSheetState();
}

class _ShareSheetState extends State<ShareSheet> {
  Future<Probe>? _probe;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _probe ??= GleanerScope.of(context).engine.probe(widget.url);
  }

  @override
  Widget build(BuildContext context) {
    final strings = GStrings.of(context);
    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        child: GSheet(
          children: [
            FutureBuilder<Probe>(
              future: _probe,
              builder: (context, snapshot) {
                final probe = snapshot.data;
                final error = snapshot.error;
                if (error != null) {
                  return Semantics(
                    liveRegion: true,
                    child: Text(
                      strings.error(
                        error is GleanerError ? error.code : ErrorCode.unknown,
                      ),
                    ),
                  );
                }
                return switch (probe) {
                  VideoProbe(:final video) => VideoReapPanel(
                    video: video,
                    compact: true,
                  ),
                  CollectionProbe(:final page) => Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        page.title.isEmpty ? strings.t('col') : page.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      GButton(
                        label: strings.t('openCollection'),
                        onPressed: () => Navigator.of(context)
                            .pushReplacementNamed<void, void>(
                              '/collection',
                              arguments: page,
                            ),
                        wide: true,
                      ),
                    ],
                  ),
                  null => GStatusRow(
                    title: strings.t('probing'),
                    leading: const PixelBasketLoop(),
                  ),
                };
              },
            ),
          ],
        ),
      ),
    );
  }
}
