import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/haptics.dart';
import '../../core/settings.dart';
import '../../core/theme.dart';
import '../../l10n/gen/app_localizations.dart';
import '../backup/backup_section.dart';
import '../scanner/scan_settings.dart';
import '../library/widgets/popover_menu.dart';
import 'customize_section.dart';

const appVersion = '1.1.0';

Future<void> showSettingsSheet(BuildContext context) => showFormSheet<void>(
  context,
  maxWidth: 520,
  maxHeight: 760,
  builder: (_) => const _SettingsSheet(),
);

class _SettingsSheet extends ConsumerWidget {
  const _SettingsSheet();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final settings = ref.watch(settingsProvider);
    final notifier = ref.read(settingsProvider.notifier);

    Widget group(String title, List<Widget> children) => Padding(
      padding: const EdgeInsets.only(bottom: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Text(
              title.toUpperCase(),
              style: TextStyle(fontSize: 13, color: context.secondaryLabel),
            ),
          ),
          Container(
            decoration: BoxDecoration(
              color: context.surface,
              borderRadius: BorderRadius.circular(12),
            ),
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: children,
            ),
          ),
        ],
      ),
    );

    return Column(
      children: [
        SheetHeader(
          title: l.settings,
          trailing: CupertinoButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(
              l.done,
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              group(l.appearance, [
                CupertinoSlidingSegmentedControl<ThemeMode>(
                  groupValue: settings.themeMode,
                  children: {
                    ThemeMode.system: _seg(l.themeSystem),
                    ThemeMode.light: _seg(l.themeLight),
                    ThemeMode.dark: _seg(l.themeDark),
                  },
                  onValueChanged: (m) {
                    if (m == null) return;
                    Haptics.selection();
                    notifier.setThemeMode(m);
                  },
                ),
              ]),
              group(l.customize, const [CustomizeSection()]),
              group(l.language, [
                CupertinoSlidingSegmentedControl<String>(
                  groupValue: settings.localeCode ?? 'system',
                  children: {
                    'system': _seg(l.languageSystem),
                    'de': _seg('Deutsch'),
                    'en': _seg('English'),
                  },
                  onValueChanged: (v) {
                    if (v == null) return;
                    Haptics.selection();
                    notifier.setLocale(v == 'system' ? null : v);
                  },
                ),
              ]),
              if (!kIsWeb && defaultTargetPlatform == TargetPlatform.iOS)
                group(l.scannerSettings, [
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              l.scanUseSystem,
                              style: TextStyle(
                                fontSize: 15,
                                color: context.label,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              l.scanUseSystemHint,
                              style: TextStyle(
                                fontSize: 13,
                                color: context.secondaryLabel,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      CupertinoSwitch(
                        value: ref.watch(scanSettingsProvider).systemScanner,
                        onChanged: (v) {
                          Haptics.selection();
                          ref
                              .read(scanSettingsProvider.notifier)
                              .setSystemScanner(v);
                        },
                      ),
                    ],
                  ),
                ]),
              group(l.searchTitle, const [SearchStatusSection()]),
              group(l.backup, const [BackupSection()]),
              group(l.about, [
                Text(
                  l.aboutText,
                  style: TextStyle(fontSize: 15, color: context.label),
                ),
                const SizedBox(height: 10),
                Text(
                  '${l.version} $appVersion',
                  style: TextStyle(fontSize: 13, color: context.secondaryLabel),
                ),
              ]),
            ],
          ),
        ),
      ],
    );
  }

  Widget _seg(String text) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 7, horizontal: 4),
    child: Text(text, style: const TextStyle(fontSize: 14)),
  );
}
