import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:gleaner_core/gleaner_core.dart';

import 'basket.dart';
import 'components/g_achievement_banner.dart';
import 'components/g_badge.dart';
import 'components/g_bar.dart';
import 'components/g_corner_ticks.dart';
import 'components/g_type_confirm.dart';
import 'components/g_typewriter.dart';
import 'components/g_button.dart';
import 'components/g_chip.dart';
import 'components/g_icon_button.dart';
import 'components/g_input_field.dart';
import 'components/g_option_row.dart';
import 'components/g_section_label.dart';
import 'components/g_segmented.dart';
import 'components/g_sheet.dart';
import 'components/g_stages.dart';
import 'components/g_status_row.dart';
import 'components/g_tabs.dart';
import 'components/g_thumb.dart';
import 'components/g_toggle.dart';
import 'icon.dart';
import 'strings.dart';
import 'theme.dart';
import 'tokens.dart';

class BrandGallery extends StatefulWidget {
  const BrandGallery({super.key});

  @override
  State<BrandGallery> createState() => _BrandGalleryState();
}

class _BrandGalleryState extends State<BrandGallery> {
  // An embedded PNG keeps the thumbnail example independent of the network.
  static final _thumbnail = MemoryImage(
    base64Decode(
      'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR4nGN49/GLCgAInAL4vUxN5QAAAABJRU5ErkJggg==',
    ),
  );

  Brightness? _brightness;
  TextDirection? _direction;
  var _preset = 1;
  var _tab = 0;
  var _toggle = true;
  var _bannerRun = 0;

  @override
  Widget build(BuildContext context) {
    final brightness = _brightness ?? Theme.of(context).brightness;
    final direction = _direction ?? Directionality.of(context);
    final arabic = direction == TextDirection.rtl;
    String local(String en, String ar) => arabic ? ar : en;
    final theme = GleanerTheme.build(
      theme: brightness == Brightness.dark
          ? ThemeChoice.dark
          : ThemeChoice.light,
    );
    final strings = GStrings(Locale(arabic ? 'ar' : 'en'));
    final chapters = strings.t('chap');

    return Localizations.override(
      context: context,
      locale: strings.locale,
      child: Directionality(
        textDirection: direction,
        child: Theme(
          data: theme,
          child: Material(
            color: theme.scaffoldBackgroundColor,
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 640),
                child: ListView(
                  padding: const EdgeInsetsDirectional.all(GTokens.space16),
                  children: [
                    Text(
                      local('Brand gallery', 'معرض الهوية'),
                      style: theme.textTheme.displayMedium?.copyWith(
                        fontSize: arabic ? 24 : 32,
                      ),
                    ),
                    GSegmented(
                      labels: [
                        strings.t('settings.theme.dark'),
                        strings.t('settings.theme.light'),
                      ],
                      selectedIndex: brightness == Brightness.dark ? 0 : 1,
                      onChanged: (index) => setState(() {
                        _brightness = index == 0
                            ? Brightness.dark
                            : Brightness.light;
                      }),
                    ),
                    const SizedBox(height: GTokens.space8),
                    GSegmented(
                      labels: [
                        GStrings.languageNames['en']!,
                        GStrings.languageNames['ar']!,
                      ],
                      selectedIndex: arabic ? 1 : 0,
                      onChanged: (index) => setState(() {
                        _direction = index == 1
                            ? TextDirection.rtl
                            : TextDirection.ltr;
                      }),
                    ),
                    GSectionLabel(local('Actions', 'الإجراءات')),
                    Wrap(
                      spacing: GTokens.space8,
                      runSpacing: GTokens.space8,
                      children: [
                        GButton(
                          label: strings.t('reap'),
                          shortcut: strings.t('shortcut.enter'),
                          icon: 'download',
                          onPressed: () => setState(() => _bannerRun++),
                        ),
                        GButton(
                          label: strings.t('cancel'),
                          shortcut: strings.t('shortcut.escape'),
                          ghost: true,
                          onPressed: _previewAction,
                        ),
                        GIconButton(
                          icon: 'settings-2',
                          tooltip: strings.t('settings'),
                          onPressed: _previewAction,
                        ),
                      ],
                    ),
                    const SizedBox(height: GTokens.space8),
                    GInputField(
                      hint: strings.t('pasteLink'),
                      leadingIcon: 'link',
                      trailing: GIconButton(
                        icon: 'search',
                        tooltip: strings.t('searchLink'),
                        onPressed: _previewAction,
                      ),
                    ),
                    GSectionLabel(local('Comments', 'التعليقات')),
                    Wrap(
                      spacing: GTokens.space8,
                      runSpacing: GTokens.space8,
                      children: [
                        for (final (index, label) in [
                          strings.t('none_p'),
                          strings.t('std_p'),
                        ].indexed)
                          GChip(
                            label: label,
                            pressed: index == _preset,
                            choice: true,
                            onPressed: () => setState(() => _preset = index),
                            icon: index == 1 ? 'comment-text' : null,
                          ),
                      ],
                    ),
                    GOptionRow(
                      icon: 'book-open',
                      label: chapters,
                      hint: local('Include chapters', 'أضف الفصول'),
                      trailing: GToggle(
                        label: chapters,
                        value: _toggle,
                        onChanged: (value) => setState(() => _toggle = value),
                      ),
                    ),
                    GTabs(
                      labels: [
                        strings.t('over'),
                        strings.t('trans'),
                        strings.t('cmts'),
                      ],
                      counts: const [null, 2, 36],
                      selectedIndex: _tab,
                      onChanged: (index) => setState(() => _tab = index),
                    ),
                    GCornerTicks(
                      child: GSectionLabel(local('Progress', 'التقدّم')),
                    ),
                    GStatusRow(
                      leading: const PixelBasketLoop(),
                      title: local('Reaping', 'جارٍ الحصاد'),
                      subtitle: local('2 of 6 videos', '2 من 6 فيديوهات'),
                      trailing: const GIcon('chevron-right', size: 16),
                    ),
                    const SizedBox(height: GTokens.space8),
                    const GBar(fraction: .4),
                    const GStages(stages: [GStage.on, GStage.run, GStage.off]),
                    const SizedBox(height: GTokens.space8),
                    const Wrap(
                      spacing: GTokens.space8,
                      children: [
                        PixelBasket(level: 0),
                        PixelBasketProgress(fraction: .5),
                        PixelBasket(level: 3),
                      ],
                    ),
                    const SizedBox(height: GTokens.space8),
                    Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: GThumb(image: _thumbnail, duration: '12:04'),
                    ),
                    const SizedBox(height: GTokens.space8),
                    GSheet(
                      label: strings.t('expT'),
                      children: [
                        GButton(
                          label: strings.t('expT'),
                          icon: 'upload',
                          wide: true,
                          onPressed: _previewAction,
                        ),
                      ],
                    ),
                    const SizedBox(height: GTokens.space12),
                    GTypewriter(
                      strings.t('home.empty'),
                      style: theme.textTheme.titleLarge,
                    ),
                    GAchievementBanner(
                      key: ValueKey((direction, _bannerRun)),
                      title: strings.t('achievement.reap'),
                      label: strings.t('cmts'),
                      count: 36,
                    ),
                    Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: GBadge(
                        icon: 'comment-text',
                        label: strings.t('cmts'),
                        count: 36,
                      ),
                    ),
                    GTypeConfirm(
                      key: ValueKey(direction),
                      word: strings.t('advanced.confirmWord'),
                      confirmLabel: strings.t('advanced.allow'),
                      onConfirmed: _previewAction,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  static void _previewAction() {}
}
