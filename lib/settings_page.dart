import 'package:flutter/material.dart';

import 'app_settings.dart';
import 'l10n/app_localizations.dart';

class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.settingsTitle)),
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 600),
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Card(
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                        child: Row(
                          children: [
                            Icon(
                              Icons.translate_rounded,
                              color: Theme.of(context).colorScheme.primary,
                            ),
                            const SizedBox(width: 12),
                            Text(
                              l10n.settingsLanguage,
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                      ValueListenableBuilder<Locale?>(
                        valueListenable: appLocaleNotifier,
                        builder: (context, locale, _) => RadioGroup<String>(
                          groupValue: locale?.languageCode ?? 'system',
                          onChanged: (value) {
                            if (value == null) return;
                            setAppLocale(
                              value == 'system' ? null : Locale(value),
                            );
                          },
                          child: Column(
                            children: [
                              RadioListTile<String>(
                                value: 'system',
                                title: Text(l10n.languageSystem),
                              ),
                              RadioListTile<String>(
                                value: 'zh',
                                title: Text(l10n.languageChinese),
                              ),
                              RadioListTile<String>(
                                value: 'ja',
                                title: Text(l10n.languageJapanese),
                              ),
                              RadioListTile<String>(
                                value: 'en',
                                title: Text(l10n.languageEnglish),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
