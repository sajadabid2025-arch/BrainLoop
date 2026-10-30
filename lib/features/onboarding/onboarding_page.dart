import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/catalog.dart';
import '../../core/localization/strings.dart';
import '../../core/state.dart';
import '../../shared/components.dart';

class OnboardingPage extends ConsumerStatefulWidget {
  const OnboardingPage({super.key});
  @override
  ConsumerState<OnboardingPage> createState() => _OnboardingPageState();
}

class _OnboardingPageState extends ConsumerState<OnboardingPage> {
  int step = 0;
  String language = 'en', character = 'character_0';
  bool busy = false;
  @override
  void initState() {
    super.initState();
    language = ref.read(appProvider).language;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Directionality(
      textDirection: directionFor(language),
      child: Scaffold(
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 620),
              child: Padding(
                padding: const EdgeInsets.all(25),
                child: Column(
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.blur_on_rounded, size: 30),
                        const SizedBox(width: 8),
                        Text('BrainLoop', style: theme.textTheme.titleLarge),
                        const Spacer(),
                        Text('${step + 1} / 3'),
                      ],
                    ),
                    const SizedBox(height: 18),
                    LinearProgressIndicator(
                      value: (step + 1) / 3,
                      minHeight: 5,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    Expanded(
                      child: AnimatedSwitcher(
                        duration:
                            ref
                                    .watch(appProvider)
                                    .preferences['reduce_motion'] ==
                                'true'
                            ? Duration.zero
                            : const Duration(milliseconds: 220),
                        child: KeyedSubtree(
                          key: ValueKey(step),
                          child: switch (step) {
                            0 => Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                const Icon(
                                  Icons.psychology_alt_rounded,
                                  size: 100,
                                ),
                                const SizedBox(height: 28),
                                Text(
                                  'A good day starts with a little play.',
                                  textAlign: TextAlign.center,
                                  style: theme.textTheme.headlineLarge,
                                ),
                                const SizedBox(height: 16),
                                const Text(
                                  'Quick brain games, gentle rewards and a collection that feels like you. Play anywhere, even offline.',
                                  textAlign: TextAlign.center,
                                ),
                              ],
                            ),
                            1 => Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const SizedBox(height: 40),
                                Text(
                                  tr(language, 'choose_language'),
                                  style: theme.textTheme.headlineMedium,
                                ),
                                const SizedBox(height: 20),
                                Expanded(
                                  child: ListView(
                                    children: languageNames.entries
                                        .map(
                                          (e) => RadioListTile<String>(
                                            title: Text(e.value),
                                            value: e.key,
                                            groupValue: language,
                                            onChanged: (v) =>
                                                setState(() => language = v!),
                                          ),
                                        )
                                        .toList(),
                                  ),
                                ),
                              ],
                            ),
                            _ => Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const SizedBox(height: 40),
                                Text(
                                  tr(language, 'choose_character'),
                                  style: theme.textTheme.headlineMedium,
                                ),
                                const SizedBox(height: 8),
                                const Text(
                                  'Choose the companion you like. You can change later.',
                                ),
                                const SizedBox(height: 24),
                                Expanded(
                                  child: GridView.count(
                                    crossAxisCount: 2,
                                    childAspectRatio: 1.12,
                                    mainAxisSpacing: 12,
                                    crossAxisSpacing: 12,
                                    children: [
                                      for (final item in characters.take(4))
                                        BrainCard(
                                          onTap: () => setState(
                                            () => character = item.id,
                                          ),
                                          child: Column(
                                            mainAxisAlignment:
                                                MainAxisAlignment.center,
                                            children: [
                                              CharacterPortrait(item: item),
                                              const SizedBox(height: 10),
                                              Text(item.name),
                                              if (character == item.id)
                                                const Icon(
                                                  Icons.check_circle_rounded,
                                                  size: 18,
                                                ),
                                            ],
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          },
                        ),
                      ),
                    ),
                    Row(
                      children: [
                        if (step > 0)
                          TextButton(
                            onPressed: () => setState(() => step--),
                            child: const Text('Back'),
                          ),
                        const Spacer(),
                        FilledButton(
                          onPressed: busy
                              ? null
                              : () async {
                                  if (step < 2) {
                                    setState(() => step++);
                                    return;
                                  }
                                  setState(() => busy = true);
                                  try {
                                    await ref
                                        .read(appProvider.notifier)
                                        .finishOnboarding(language, character);
                                    if (context.mounted) context.go('/');
                                  } catch (e) {
                                    if (context.mounted) {
                                      setState(() => busy = false);
                                      showFriendlyError(context, e);
                                    }
                                  }
                                },
                          child: Text(
                            step == 2
                                ? tr(language, 'get_started')
                                : 'Continue',
                          ),
                        ),
                      ],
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
}
