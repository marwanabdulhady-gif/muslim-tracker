import 'package:flutter/material.dart';

import '../../l10n/app_localizations.dart';
import '../../theme/app_palette.dart';
import '../../theme/app_tokens.dart';
import '../journal/doodle_icons.dart';

/// Search field at the top of Settings (UX: eighteen sections is a scroll,
/// not a choice). 56dp tall, clear button appears once there is text.
class SettingsSearchField extends StatelessWidget {
  final TextEditingController controller;
  final ValueChanged<String> onChanged;
  const SettingsSearchField({super.key, required this.controller, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final p = context.palette;
    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(AppSpace.gutter, 0, AppSpace.page, 20),
      child: TextField(
        controller: controller,
        onChanged: onChanged,
        textInputAction: TextInputAction.search,
        decoration: InputDecoration(
          hintText: l10n.get('settingsSearchHint'),
          prefixIcon: const Doodle(Icons.search),
          suffixIcon: controller.text.isEmpty
              ? null
              : IconButton(
                  icon: const Doodle(Icons.close_rounded),
                  tooltip: l10n.get('settingsSearchClear'),
                  onPressed: () {
                    controller.clear();
                    onChanged('');
                  },
                ),
          filled: true,
          fillColor: p.cardAlt,
          constraints: const BoxConstraints(minHeight: 56),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(AppRadius.md),
            borderSide: BorderSide(color: p.border),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(AppRadius.md),
            borderSide: BorderSide(color: p.border),
          ),
        ),
      ),
    );
  }
}

/// Gentle empty state: no match is not an error.
class SettingsSearchEmpty extends StatelessWidget {
  final VoidCallback onClear;
  const SettingsSearchEmpty({super.key, required this.onClear});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final p = context.palette;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.page, vertical: 32),
      child: Column(
        children: [
          const Text('🔍', style: TextStyle(fontSize: 36)),
          const SizedBox(height: 12),
          Text(l10n.get('settingsSearchEmpty'),
              textAlign: TextAlign.center,
              style: context.text.bodyLarge?.copyWith(color: p.muted, height: 1.5)),
          const SizedBox(height: 12),
          TextButton(
            onPressed: onClear,
            style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
            child: Text(l10n.get('settingsSearchClear')),
          ),
        ],
      ),
    );
  }
}
