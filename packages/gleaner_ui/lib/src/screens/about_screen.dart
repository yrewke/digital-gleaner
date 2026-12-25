import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:gleaner_core/gleaner_core.dart';

import '../basket.dart';
import '../components/g_button.dart';
import '../components/g_option_row.dart';
import '../components/g_section_label.dart';
import '../components/g_status_row.dart';
import '../icon.dart';
import '../scope.dart';
import '../strings.dart';
import '../theme.dart';
import '../tokens.dart';
import 'settings_layout.dart';

class AboutScreen extends StatefulWidget {
  const AboutScreen({super.key, required this.appVersion});

  final String appVersion;

  @override
  State<AboutScreen> createState() => _AboutScreenState();
}

class _AboutScreenState extends State<AboutScreen> {
  static const _fontLicences = [
    'NOTICE.md',
    'DS-Arabic-Pixel-NOTICE.md',
    'IBM-PC-fonts-CC-BY-SA-4.0.txt',
    'ArabicPixel-CC0.txt',
    'BitsyArabic-CC0.txt',
    'NotoSansArabic-OFL.txt',
    'Rooyin-OFL.txt',
  ];

  Future<EngineStatus>? _status;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _status ??= GleanerScope.of(context).engine.status();
  }

  Future<void> _showLicence(String name, Future<String> text) =>
      showDialog<void>(
        context: context,
        animationStyle: MediaQuery.disableAnimationsOf(context)
            ? AnimationStyle.noAnimation
            : null,
        builder: (dialog) {
          final strings = GStrings.of(dialog);
          return AlertDialog(
            title: Text(name),
            scrollable: true,
            content: FutureBuilder<String>(
              future: text,
              builder: (context, snapshot) => SelectableText(
                snapshot.data ??
                    strings.t(
                      snapshot.hasError
                          ? 'about.licenceError'
                          : 'about.loading',
                    ),
                textDirection: snapshot.hasData ? TextDirection.ltr : null,
              ),
            ),
            actions: [
              GButton(
                label: strings.t('close'),
                onPressed: () => Navigator.pop(dialog),
              ),
            ],
          );
        },
      );

  String _diagnostics(
    GStrings strings,
    EngineStatus? status,
    List<String> details,
  ) {
    String flag(bool? value) => strings.t(switch (value) {
      true => 'about.ok',
      false => 'about.problem',
      null => 'settings.unknown',
    });

    return [
      '${strings.t('about.appVersion')} ${widget.appVersion}',
      '${strings.t('upd')} ${status?.version ?? strings.t('settings.unknown')}',
      if (status != null) ...[
        // The real tool names belong here and in the licences only.
        ...status.parts,
        strings.withValue('about.ready', flag(status.ready)),
        if (status.previousVersion case final version?)
          strings.withValue('about.previous', version),
        if (status.lastChecked case final checked?)
          strings.withValue('about.lastChecked', checked.toIso8601String()),
        strings.withValue('about.smokeTest', flag(status.lastSmokeTestOk)),
        strings.withValue('about.runtime', flag(status.jsRuntimeOk)),
        if (!status.jsRuntimeOk) ...[
          ?status.jsRuntimeProblem,
          strings.t('settings.checkUpdate'),
        ],
      ],
      '',
      strings.t('logs'),
      if (details.isEmpty) strings.t('about.noErrors'),
      ...details,
    ].join('\n');
  }

  Future<void> _copy(String text) async {
    final sink = GleanerScope.of(context).exportSink;
    final strings = GStrings.of(context);
    String message;
    try {
      await sink.copyText(text);
      message = strings.t('about.copied');
    } catch (_) {
      message = strings.error(ErrorCode.unknown);
    }
    if (mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final services = GleanerScope.of(context);
    final strings = GStrings.of(context);
    final bundle = DefaultAssetBundle.of(context);
    final sourceUrl = strings.t('about.sourceUrl');
    return ListenableBuilder(
      listenable: services.diagnostics,
      builder: (context, _) => FutureBuilder<EngineStatus>(
        future: _status,
        builder: (context, snapshot) {
          final status = snapshot.data;
          final diagnostics = _diagnostics(
            strings,
            status,
            services.diagnostics.details,
          );
          return SettingsLayout(
            title: strings.t('about'),
            children: [
              Padding(
                padding: const EdgeInsetsDirectional.symmetric(
                  vertical: GTokens.space12,
                ),
                child: Row(
                  spacing: GTokens.space14,
                  children: [
                    const PixelBasket(level: 3, pixelSize: 4),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            strings.t('name'),
                            style: TextStyle(
                              fontSize: strings.locale.languageCode == 'ar'
                                  ? 24
                                  : 32,
                              fontFamily: GleanerTheme.latin,
                              fontFamilyFallback: const [
                                GleanerTheme.arabicPixel,
                              ],
                              package: 'gleaner_ui',
                              height: 1.5,
                            ),
                          ),
                          Text('${strings.t('ver')} ${widget.appVersion}'),
                          Text(
                            '${strings.t('upd')} ${status?.version ?? strings.t('settings.unknown')}',
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              GStatusRow(
                leading: const GIcon('lock'),
                title: strings.t('priv'),
                subtitle: strings.t('about.privacy'),
              ),
              GOptionRow(label: strings.t('credit')),
              GOptionRow(label: strings.t('about.gpl')),
              GButton(
                label: strings.t('about.fullLicence'),
                ghost: true,
                onPressed: () => _showLicence(
                  strings.t('about.gpl'),
                  bundle.loadString('assets/LICENSE'),
                ),
              ),
              if (sourceUrl.isNotEmpty)
                GOptionRow(
                  label: strings.t('about.source'),
                  hint: GStrings.isolateLtr(sourceUrl),
                ),
              const SizedBox(height: GTokens.space12),
              GSectionLabel(strings.t('lic')),
              for (final entry in services.licenseTexts.entries)
                InkWell(
                  onTap: () => _showLicence(
                    strings.t(entry.key),
                    Future.value(entry.value),
                  ),
                  child: GOptionRow(
                    label: strings.t(entry.key),
                    trailing: const GIcon('chevron-right', size: 16),
                  ),
                ),
              for (final file in _fontLicences)
                InkWell(
                  onTap: () => _showLicence(
                    file,
                    bundle.loadString(
                      'packages/gleaner_ui/assets/fonts/licenses/$file',
                    ),
                  ),
                  child: GOptionRow(
                    label: file,
                    trailing: const GIcon('chevron-right', size: 16),
                  ),
                ),
              const SizedBox(height: GTokens.space8),
              GButton(
                label: strings.t('about.packageLicences'),
                ghost: true,
                onPressed: () => showLicensePage(
                  context: context,
                  applicationName: strings.t('name'),
                  applicationVersion: widget.appVersion,
                ),
              ),
              const SizedBox(height: GTokens.space12),
              GSectionLabel(strings.t('about.diagnostics')),
              Padding(
                padding: const EdgeInsetsDirectional.symmetric(
                  vertical: GTokens.space8,
                ),
                child: SelectableText(diagnostics),
              ),
              GButton(
                label: strings.t('export.copy'),
                icon: 'copy',
                ghost: true,
                onPressed: () => _copy(diagnostics),
              ),
            ],
          );
        },
      ),
    );
  }
}
