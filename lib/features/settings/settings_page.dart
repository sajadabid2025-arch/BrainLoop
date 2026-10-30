import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/catalog.dart';
import '../../core/localization/strings.dart';
import '../../core/state.dart';
import '../../shared/components.dart';

class SettingsPage extends ConsumerWidget {
  const SettingsPage({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(
      appProvider.select(
        (state) => (state.profile, state.preferences, state.owned),
      ),
    );
    final state = ref.read(appProvider);
    final controller = ref.read(appProvider.notifier);
    final prefs = state.preferences;
    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: PageFrame(
        maxWidth: 750,
        children: [
          const SectionHeading('General'),
          BrainCard(
            onTap: () => _editName(context, ref, state.name),
            child: Row(
              children: [
                const Icon(Icons.edit_outlined),
                const SizedBox(width: 12),
                const Expanded(child: Text('Display name')),
                Text(state.name),
                const Icon(Icons.chevron_right_rounded),
              ],
            ),
          ),
          const SizedBox(height: 10),
          BrainCard(
            onTap: () => _languages(context, ref),
            child: Row(
              children: [
                const Icon(Icons.language),
                const SizedBox(width: 12),
                const Expanded(child: Text('Language')),
                Flexible(
                  child: Text(
                    languageNames[state.language] ?? 'English',
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const Icon(Icons.chevron_right_rounded),
              ],
            ),
          ),
          const SectionHeading('Appearance'),
          BrainCard(
            child: Column(
              children: [
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    children: [
                      for (final appearance in ['system', 'light', 'dark'])
                        ChoiceChip(
                          label: Text(
                            '${appearance[0].toUpperCase()}${appearance.substring(1)}',
                          ),
                          selected:
                              (prefs['appearance'] as String? ?? 'system') ==
                              appearance,
                          onSelected: (_) => controller.preference(
                            'appearance',
                            appearance,
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Current theme'),
                  subtitle: Text(cosmeticById(state.themeId).name),
                  trailing: const Icon(Icons.palette_outlined),
                  onTap: () => _themes(context, ref),
                ),
              ],
            ),
          ),
          const SectionHeading('Gameplay & accessibility'),
          ...<String, String>{
            'sound': 'Sound effects',
            'haptics': 'Haptics',
            'reduce_motion': 'Reduce motion',
            'reduce_effects': 'Reduce effects',
            'large_text': 'Large text',
            'high_contrast': 'High contrast',
            'color_blind': 'Color-blind friendly markers',
          }.entries.map(
            (entry) => Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: BrainCard(
                padding: const EdgeInsets.symmetric(
                  horizontal: 17,
                  vertical: 3,
                ),
                child: SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(entry.value),
                  value: prefs[entry.key] == 'true',
                  onChanged: (value) =>
                      controller.preference(entry.key, '$value'),
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          const BrainCard(
            child: ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(Icons.notifications_none_rounded),
              title: Text('Reminders & music'),
              subtitle: Text('Available in a future update.'),
            ),
          ),
          const SectionHeading('Data & privacy'),
          const BrainCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Stored on this device',
                  style: TextStyle(fontWeight: FontWeight.w800),
                ),
                SizedBox(height: 8),
                Text(
                  'Your game history, wallet transactions and collection are saved locally. Sync, backup, and account linking are planned for a future update. No network is needed to play.',
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          const Center(
            child: Text('BrainLoop 0.1.0 · Play • Think • Compete • Collect'),
          ),
        ],
      ),
    );
  }

  Future<void> _editName(
    BuildContext context,
    WidgetRef ref,
    String initial,
  ) async {
    final input = TextEditingController(text: initial);
    await showDialog<void>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: const Text('Display name'),
        content: TextField(controller: input, maxLength: 32, autofocus: true),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () async {
              try {
                await ref.read(appProvider.notifier).rename(input.text);
                if (dialog.mounted) Navigator.pop(dialog);
              } catch (error) {
                if (dialog.mounted) showFriendlyError(dialog, error);
              }
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
    input.dispose();
  }

  void _themes(BuildContext context, WidgetRef ref) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheet) => SafeArea(
        child: SizedBox(
          height: MediaQuery.sizeOf(sheet).height * .72,
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              Text(
                'Your themes',
                style: Theme.of(sheet).textTheme.headlineMedium,
              ),
              const SizedBox(height: 16),
              ...themes.map(
                (item) => Consumer(
                  builder: (context, ref, _) {
                    ref.watch(inventoryStateProvider);
                    final state = ref.read(appProvider);
                    return ListTile(
                      leading: CharacterPortrait(item: item, size: 42),
                      title: Text(item.name),
                      subtitle: Text(
                        state.owns(item.id)
                            ? 'Owned'
                            : '${item.price} ${item.currency} in Shop',
                      ),
                      onTap: state.owns(item.id)
                          ? () async {
                              await ref
                                  .read(appProvider.notifier)
                                  .equipItem(item);
                              if (context.mounted) Navigator.pop(context);
                            }
                          : null,
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _languages(BuildContext context, WidgetRef ref) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheet) => SafeArea(
        child: SizedBox(
          height: MediaQuery.sizeOf(sheet).height * .72,
          child: ListView(
            padding: const EdgeInsets.all(18),
            children: [
              Text('Language', style: Theme.of(sheet).textTheme.headlineMedium),
              ...languageNames.entries.map(
                (entry) => ListTile(
                  title: Text(entry.value),
                  onTap: () async {
                    await ref.read(appProvider.notifier).language(entry.key);
                    if (sheet.mounted) Navigator.pop(sheet);
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
