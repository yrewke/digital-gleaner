import 'package:flutter/material.dart';
import 'package:gleaner_core/gleaner_core.dart';

import '../components/g_bar.dart';
import '../components/g_button.dart';
import '../components/g_option_row.dart';
import '../components/g_section_label.dart';
import '../components/g_segmented.dart';
import '../components/g_status_row.dart';
import '../components/g_toggle.dart';
import '../icon.dart';
import '../scope.dart';
import '../strings.dart';
import '../tokens.dart';
import 'comment_preset_sheet.dart';
import 'settings_layout.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  Future<EngineStatus>? _status;
  Future<String>? _defaultFolder;
  Future<void> _pendingSave = Future.value();
  final _stages = <UpdateStage, double?>{};
  UpdateFinished? _outcome;
  ErrorCode? _updateError;
  bool _updating = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final services = GleanerScope.of(context);
    _status ??= services.engine.status();
    _defaultFolder ??= services.defaultSaveFolder?.call();
  }

  void _save(GleanerSettings Function(GleanerSettings) edit) {
    final controller = GleanerScope.of(context).settings;
    _pendingSave = _pendingSave.then((_) async {
      try {
        await controller.update(edit(controller.current));
      } catch (_) {
        if (mounted) _showError();
      }
    });
  }

  void _showError() {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(GStrings.of(context).error(ErrorCode.unknown))),
    );
  }

  Future<void> _preset(ReapSettings defaults) async {
    final selected = await CommentPresetSheet.show(context, defaults);
    if (!mounted || selected == null) return;
    _save(
      (current) => current.copyWith(
        defaultReap: ReapSettings(
          preset: selected.preset,
          customLimits: selected.customLimits,
          transcriptLangs: current.defaultReap.transcriptLangs,
          advanced: current.defaultReap.advanced,
        ),
      ),
    );
  }

  Future<void> _advanced(ReapSettings defaults) async {
    final selected = await Navigator.of(
      context,
    ).pushNamed<Map<String, Object>>('/advanced', arguments: defaults.advanced);
    if (!mounted || selected == null) return;
    _save(
      (current) => current.copyWith(
        defaultReap: ReapSettings(
          preset: current.defaultReap.preset,
          customLimits: current.defaultReap.customLimits,
          transcriptLangs: current.defaultReap.transcriptLangs,
          advanced: selected,
        ),
      ),
    );
  }

  Future<void> _pickFolder(Future<String?> Function() pick) async {
    try {
      final folder = await pick();
      if (mounted && folder != null) {
        _save((current) => current.copyWith(saveFolder: folder));
      }
    } catch (_) {
      if (mounted) _showError();
    }
  }

  Future<void> _update() async {
    final services = GleanerScope.of(context);
    final engine = services.engine;
    setState(() {
      _updating = true;
      _stages.clear();
      _outcome = null;
      _updateError = null;
    });
    try {
      await for (final event in engine.update()) {
        // The raw reason names the tools: it goes to diagnostics, not here.
        if (event case UpdateFinished(:final detail?)) {
          services.diagnostics.record(
            GleanerError(ErrorCode.unknown, detail: 'update: $detail'),
          );
        }
        if (!mounted) continue;
        setState(() {
          switch (event) {
            case UpdateProgress(:final stage, :final fraction):
              _stages[stage] = fraction;
            case UpdateFinished():
              _outcome = event;
          }
        });
      }
    } on GleanerError catch (error) {
      if (mounted) setState(() => _updateError = error.code);
    } finally {
      if (mounted) {
        setState(() {
          _updating = false;
          _status = engine.status();
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final strings = GStrings.of(context);
    final services = GleanerScope.of(context);
    final controller = services.settings;
    final picker = services.pickSaveFolder;
    return StreamBuilder<GleanerSettings>(
      stream: controller.changes,
      builder: (context, _) {
        final config = controller.current;
        final defaults = config.defaultReap;
        return SettingsLayout(
          title: strings.t('settings'),
          children: [
            GSectionLabel(strings.t('settings.text')),
            InkWell(
              onTap: () => _preset(defaults),
              child: GOptionRow(
                label: strings.t('cpreset'),
                hint: strings.commentPreset(defaults.preset),
                trailing: const GIcon('chevron-right', size: 16),
              ),
            ),
            GOptionRow(
              label: strings.t('settings.originalOnly'),
              hint: strings.t('settings.originalHint'),
              trailing: GToggle(
                label: strings.t('settings.originalOnly'),
                value: config.originalLanguageOnly,
                onChanged: (value) => _save(
                  (current) => current.copyWith(originalLanguageOnly: value),
                ),
              ),
            ),
            InkWell(
              onTap: () => _advanced(defaults),
              child: GOptionRow(
                label: strings.t('settings.advancedDefaults'),
                trailing: const GIcon('chevron-right', size: 16),
              ),
            ),
            const SizedBox(height: GTokens.space12),
            GSectionLabel(strings.t('settings.appearance')),
            GOptionRow(label: strings.t('settings.theme')),
            GSegmented(
              labels: [
                for (final theme in ThemeChoice.values)
                  strings.t('settings.theme.${theme.name}'),
              ],
              selectedIndex: config.theme.index,
              onChanged: (index) => _save(
                (current) => current.copyWith(theme: ThemeChoice.values[index]),
              ),
            ),
            GOptionRow(label: strings.t('settings.font')),
            GSegmented(
              labels: [
                for (final mode in FontMode.values)
                  strings.t('settings.font.${mode.name}'),
              ],
              selectedIndex: config.fontMode.index,
              onChanged: (index) => _save(
                (current) => current.copyWith(fontMode: FontMode.values[index]),
              ),
            ),
            GOptionRow(label: strings.t('settings.language')),
            GSegmented(
              labels: [
                GStrings.languageNames['ar']!,
                GStrings.languageNames['en']!,
              ],
              selectedIndex: config.locale == 'en' ? 1 : 0,
              onChanged: (index) => _save(
                (current) => current.copyWith(locale: index == 0 ? 'ar' : 'en'),
              ),
            ),
            const SizedBox(height: GTokens.space12),
            GSectionLabel(strings.t('dStore')),
            FutureBuilder<String>(
              future: _defaultFolder,
              builder: (context, snapshot) {
                final path = config.saveFolder ?? snapshot.data;
                return InkWell(
                  onTap: picker == null ? null : () => _pickFolder(picker),
                  child: GOptionRow(
                    label: strings.t('folder'),
                    hint: path == null
                        ? strings.t('settings.unknown')
                        : GStrings.isolateLtr(path),
                    trailing: const GIcon('folder', size: 16),
                  ),
                );
              },
            ),
            const SizedBox(height: GTokens.space12),
            GSectionLabel(strings.t('upd')),
            FutureBuilder<EngineStatus>(
              future: _status,
              builder: (context, snapshot) {
                final status = snapshot.data;
                final problem = status?.jsRuntimeProblem;
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    GOptionRow(
                      label: strings.t('ver'),
                      hint:
                          _outcome?.version ??
                          status?.version ??
                          strings.t('settings.unknown'),
                    ),
                    if (status?.jsRuntimeOk == false)
                      GStatusRow(
                        title: strings.t('settings.runtimeWarning'),
                        subtitle: [
                          ?problem,
                          strings.t('settings.checkUpdate'),
                        ].join('\n'),
                      ),
                  ],
                );
              },
            ),
            const SizedBox(height: GTokens.space8),
            GButton(
              label: strings.t('settings.checkUpdate'),
              icon: 'refresh',
              ghost: true,
              onPressed: _updating ? null : _update,
            ),
            for (final MapEntry(:key, :value) in _stages.entries) ...[
              GOptionRow(label: strings.t('update.stage.${key.name}')),
              if (value != null) GBar(fraction: value),
            ],
            if (_outcome case final outcome?)
              GStatusRow(
                title: strings.withValue(
                  'update.outcome.${outcome.outcome.name}',
                  outcome.version,
                ),
              ),
            if (_updateError case final error?)
              GStatusRow(
                title: strings.t('update.outcome.failed'),
                subtitle: strings.error(error),
              ),
            const SizedBox(height: GTokens.space12),
            InkWell(
              onTap: () => Navigator.of(context).pushNamed<void>('/about'),
              child: GOptionRow(
                label: strings.t('s6'),
                trailing: const GIcon('chevron-right', size: 16),
              ),
            ),
          ],
        );
      },
    );
  }
}
