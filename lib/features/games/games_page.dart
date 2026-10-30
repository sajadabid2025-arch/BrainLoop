import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/catalog.dart';
import '../../core/design/brain_style.dart';
import '../../core/localization/strings.dart';
import '../../core/state.dart';
import '../../shared/components.dart';
import 'game_logic.dart';

class GamesPage extends ConsumerStatefulWidget {
  const GamesPage({super.key});
  @override
  ConsumerState<GamesPage> createState() => _GamesPageState();
}

class _GamesPageState extends ConsumerState<GamesPage> {
  String query = '', filter = 'All';
  @override
  Widget build(BuildContext context) {
    ref.watch(appProvider.select((state) =>
      (state.profile, state.preferences, state.sessions, state.bestScores)));
    final state = ref.read(appProvider);
    final favoriteIds = (state.preferences['game_favorites'] as String? ?? '')
        .split(',').toSet();
    final recentIds = state.sessions.map((e) => e['game_id'] as String).toSet();
    const categories = [
      'All', 'Favorites', 'Recent', 'logic', 'memory', 'math',
      'words', 'focus', 'speed', 'visual', 'relax',
    ];
    final filtered = games.where((game) {
      if (game.wordGame && !supportsWordGames(state.language)) return false;
      if (!('${game.name} ${game.description}'.toLowerCase()
          .contains(query.toLowerCase()))) return false;
      if (filter == 'Favorites') return favoriteIds.contains(game.id);
      if (filter == 'Recent') return recentIds.contains(game.id);
      return filter == 'All' || game.area.name == filter;
    }).toList();
    return PageFrame(children: [
      Text(tr(state.language, 'games.hero'),
        style: Theme.of(context).textTheme.headlineLarge),
      const SizedBox(height: 6),
      Text(tr(state.language, 'games.subtitle'),
        style: TextStyle(color: BrainStyle.mutedText(context))),
      const SizedBox(height: 22),
      TextField(
        onChanged: (v) => setState(() => query = v),
        decoration: InputDecoration(
          prefixIcon: const Icon(Icons.search_rounded),
          hintText: tr(state.language, 'games.search'),
          border: OutlineInputBorder(borderRadius: BrainStyle.r30,
            borderSide: BorderSide.none),
          enabledBorder: OutlineInputBorder(borderRadius: BrainStyle.r30,
            borderSide: BorderSide(color: Theme.of(context)
              .colorScheme.outlineVariant.withValues(alpha: .25))),
        ),
      ),
      const SizedBox(height: 16),
      SizedBox(height: 45, child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: categories.length,
        separatorBuilder: (_, _) => const SizedBox(width: 7),
        itemBuilder: (context, i) {
          final value = categories[i];
          return ChoiceChip(
            avatar: switch (value) {
              'Favorites' => const Icon(Icons.favorite_border_rounded, size: 17),
              'Recent' => const Icon(Icons.schedule_rounded, size: 17),
              'logic' => const Icon(Icons.psychology_outlined, size: 17),
              'memory' => const Icon(Icons.memory_rounded, size: 17),
              'math' => const Icon(Icons.calculate_outlined, size: 17),
              _ => null,
            },
            label: Text(tr(state.language, 'games.filter.$value')),
            selected: filter == value,
            selectedColor: BrainStyle.violet,
            labelStyle: TextStyle(color: filter == value ? Colors.white : null,
              fontWeight: FontWeight.w600),
            onSelected: (_) => setState(() => filter = value),
          );
        },
      )),
      SectionHeading(tr(state.language, 'games')),
      if (filtered.isEmpty) EmptyState(
        icon: Icons.search_off_rounded,
        title: tr(state.language, 'games.empty'),
        message: tr(state.language, 'games.empty_hint'),
      ) else LayoutBuilder(builder: (context, box) {
        final columns = box.maxWidth >= 1040 ? 4
          : box.maxWidth >= 750 ? 3
          : box.maxWidth >= 340 ? 2 : 1;
        return GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: filtered.length,
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: columns,
            mainAxisSpacing: 12,
            crossAxisSpacing: 12,
            mainAxisExtent: columns == 1 ? 205 : 211,
          ),
          itemBuilder: (context, i) {
            final game = filtered[i];
            return GameCard(
              compact: true,
              game: game,
              best: state.best(game.id),
              favorite: favoriteIds.contains(game.id),
              onTap: () => context.push('/game/${game.id}'),
              onFavorite: () => ref.read(appProvider.notifier)
                .toggleGameFavorite(game.id),
            );
          },
        );
      }),
      if (!supportsWordGames(state.language)) Padding(
        padding: const EdgeInsets.only(top: 18),
        child: Text(tr(state.language, 'games.dictionary_unavailable')),
      ),
    ]);
  }
}
