import 'package:flutter/material.dart';

enum BrainArea { memory, logic, math, focus, speed, words, visual, relax }

enum PlayMode { classic, endless, hardcore, zen, daily }

enum GameDifficulty { easy, medium, hard, expert, master }

class GameSpec {
  const GameSpec(
    this.id,
    this.name,
    this.description,
    this.area,
    this.icon, {
    this.modes = const [PlayMode.classic, PlayMode.daily],
    this.wordGame = false,
  });
  final String id, name, description;
  final BrainArea area;
  final IconData icon;
  final List<PlayMode> modes;
  final bool wordGame;
}

const games = <GameSpec>[
  GameSpec(
    'pattern',
    'Pattern Master',
    'Find the next shape',
    BrainArea.logic,
    Icons.auto_awesome_outlined,
    modes: [PlayMode.classic, PlayMode.zen, PlayMode.daily],
  ),
  GameSpec(
    'sequence',
    'Number Sequence',
    'Follow the number rule',
    BrainArea.math,
    Icons.tag,
  ),
  GameSpec(
    'math_rush',
    'Math Rush',
    'Solve against the clock',
    BrainArea.math,
    Icons.bolt,
    modes: [PlayMode.classic, PlayMode.hardcore, PlayMode.daily],
  ),
  GameSpec(
    'missing',
    'Missing Number',
    'Fill the number grid',
    BrainArea.math,
    Icons.grid_3x3,
  ),
  GameSpec(
    'memory_cards',
    'Memory Cards',
    'Find matching pairs',
    BrainArea.memory,
    Icons.style_outlined,
    modes: [PlayMode.classic, PlayMode.endless, PlayMode.zen],
  ),
  GameSpec(
    'flash',
    'Flash Memory',
    'Remember a quick sequence',
    BrainArea.memory,
    Icons.flash_on_outlined,
  ),
  GameSpec(
    'color_recall',
    'Color Recall',
    'Repeat the color pattern',
    BrainArea.memory,
    Icons.palette_outlined,
  ),
  GameSpec(
    'path_memory',
    'Path Memory',
    'Trace the hidden route',
    BrainArea.memory,
    Icons.route_outlined,
  ),
  GameSpec(
    'word_builder',
    'Word Builder',
    'Build a word from letters',
    BrainArea.words,
    Icons.abc,
    wordGame: true,
  ),
  GameSpec(
    'word_search',
    'Word Search',
    'Find the hidden word',
    BrainArea.words,
    Icons.search,
    wordGame: true,
    modes: [PlayMode.classic, PlayMode.zen],
  ),
  GameSpec(
    'anagram',
    'Anagram',
    'Unscramble the letters',
    BrainArea.words,
    Icons.shuffle,
    wordGame: true,
  ),
  GameSpec(
    'word_rush',
    'Word Rush',
    'Spell before time runs out',
    BrainArea.words,
    Icons.timer_outlined,
    wordGame: true,
  ),
  GameSpec(
    'odd_one',
    'Odd One Out',
    'Spot the different tile',
    BrainArea.visual,
    Icons.filter_center_focus,
  ),
  GameSpec(
    'shape_logic',
    'Shape Logic',
    'Complete the shape series',
    BrainArea.logic,
    Icons.category_outlined,
  ),
  GameSpec(
    'rotation',
    'Rotation Challenge',
    'Rotate shapes in your mind',
    BrainArea.visual,
    Icons.rotate_right,
  ),
  GameSpec(
    'connect',
    'Connect Paths',
    'Join the nodes in order',
    BrainArea.logic,
    Icons.polyline_outlined,
  ),
  GameSpec(
    'focus_tap',
    'Focus Tap',
    'Tap only the target',
    BrainArea.focus,
    Icons.ads_click,
  ),
  GameSpec(
    'reaction',
    'Reaction Time',
    'Wait for green, then tap',
    BrainArea.speed,
    Icons.speed,
  ),
  GameSpec(
    'color_match',
    'Color Match',
    'Match the ink, not the word',
    BrainArea.focus,
    Icons.color_lens_outlined,
  ),
  GameSpec(
    'mental_math',
    'Mental Math',
    'Work through layered sums',
    BrainArea.math,
    Icons.calculate_outlined,
  ),
  GameSpec(
    'code_breaker',
    'Code Breaker',
    'Deduce the hidden code',
    BrainArea.logic,
    Icons.password,
  ),
  GameSpec(
    'riddle',
    'Logic Riddle',
    'Think through a short puzzle',
    BrainArea.logic,
    Icons.lightbulb_outline,
  ),
  GameSpec(
    'sort',
    'Sort It',
    'Arrange the numbers',
    BrainArea.focus,
    Icons.sort,
    modes: [PlayMode.classic, PlayMode.zen, PlayMode.daily],
  ),
  GameSpec(
    'boss',
    'Brain Boss',
    'A mixed brain workout',
    BrainArea.logic,
    Icons.workspace_premium_outlined,
  ),
];

GameSpec gameById(String id) => games.firstWhere((g) => g.id == id);

class Cosmetic {
  const Cosmetic(
    this.id,
    this.name,
    this.kind,
    this.price,
    this.currency,
    this.icon,
    this.color,
  );
  final String id, name, kind, currency;
  final int price;
  final IconData icon;
  final Color color;
  String get rarity => price == 0
      ? 'Starter'
      : price < 180
      ? 'Common'
      : price < 400
      ? 'Rare'
      : 'Epic';
  String get personality => kind == 'character'
      ? const [
          'Bright and curious',
          'A quiet stargazer',
          'Quick with patterns',
          'Thoughtful and kind',
          'Always exploring',
          'Full of energy',
          'Calm under pressure',
          'Bold and warm',
          'Cool and focused',
          'A clever dreamer',
        ][int.parse(id.split('_').last) % 10]
      : 'A fresh look for your collection';
}

const _names = <String>[
  'Byte',
  'Nova',
  'Kiro',
  'Nori',
  'Orbit',
  'Bolt',
  'Luna',
  'Ember',
  'Frost',
  'Miko',
  'Pixel',
  'Astra',
  'Clover',
  'Echo',
  'Sora',
  'Ripple',
  'Vega',
  'Moss',
  'Zuri',
  'Sol',
];
const _colors = <Color>[
  Color(0xFF7175EC),
  Color(0xFFEE7DA4),
  Color(0xFF54BCBB),
  Color(0xFFE7AA62),
  Color(0xFF8E78DD),
  Color(0xFFF0806F),
  Color(0xFF559ECB),
  Color(0xFFA9B972),
];
const _icons = <IconData>[
  Icons.android_rounded,
  Icons.star_rounded,
  Icons.pets_rounded,
  Icons.cloud_rounded,
  Icons.blur_circular_rounded,
  Icons.electric_bolt_rounded,
  Icons.nightlight_round,
  Icons.local_fire_department_rounded,
];

final characters = List<Cosmetic>.generate(
  20,
  (i) => Cosmetic(
    'character_$i',
    _names[i],
    'character',
    i == 0 ? 0 : 80 + i * 24,
    i < 8 ? 'coins' : 'diamonds',
    _icons[i % 8],
    _colors[i % 8],
  ),
);
final avatars = List<Cosmetic>.generate(
  52,
  (i) => Cosmetic(
    'avatar_$i',
    'Avatar ${i + 1}',
    'avatar',
    i == 0 ? 0 : 30 + i * 6,
    i < 35 ? 'coins' : 'diamonds',
    _icons[i % 8],
    _colors[(i + 3) % 8],
  ),
);

const themeNames = <String>[
  'Clean White',
  'Midnight',
  'AMOLED',
  'Ocean',
  'Aurora',
  'Galaxy',
  'Frost',
  'Sakura',
  'Forest',
  'Sunset',
  'Desert',
  'Cyber',
  'Purple Dream',
  'Candy',
  'Retro',
  'Pixel',
  'Paper',
  'Glass',
  'Monochrome',
  'Royal',
  'Lava',
  'Arctic',
  'Night Sky',
  'Minimal Pro',
];
const themeColors = <Color>[
  Color(0xFF6759DD),
  Color(0xFF8E86F2),
  Color(0xFFA7A7EA),
  Color(0xFF388FBC),
  Color(0xFF55A993),
  Color(0xFF7667C8),
  Color(0xFF6BAEB9),
  Color(0xFFD776A7),
  Color(0xFF60866A),
  Color(0xFFD98362),
  Color(0xFFB88A58),
  Color(0xFF4CACC1),
  Color(0xFF9874C1),
  Color(0xFFCB78A8),
  Color(0xFFB47070),
  Color(0xFF718BC1),
  Color(0xFF777A84),
  Color(0xFF80A9AD),
  Color(0xFF777777),
  Color(0xFF8D75BD),
  Color(0xFFC26556),
  Color(0xFF76AAB4),
  Color(0xFF6B82B6),
  Color(0xFF606BA5),
];
final themes = List<Cosmetic>.generate(
  24,
  (i) => Cosmetic(
    'theme_$i',
    themeNames[i],
    'theme',
    i == 0 ? 0 : 160 + i * 15,
    i < 12 ? 'coins' : 'diamonds',
    Icons.palette_outlined,
    themeColors[i],
  ),
);
const effectNames = <String>[
  'Spark',
  'Fire',
  'Ice Break',
  'Lightning',
  'Rainbow',
  'Galaxy',
  'Crystal',
  'Petals',
  'Meteor',
  'Fireworks',
  'Confetti',
  'Ripple',
  'Shimmer',
  'Stardust',
  'Bubbles',
  'Pulse',
  'Comet',
  'Snow',
  'Flare',
  'Bloom',
  'Echo',
  'Wave',
  'Glitter',
  'Orbit',
  'Prism',
  'Breeze',
  'Dusk',
  'Neon',
  'Aura',
  'Sunbeam',
];
final effects = List<Cosmetic>.generate(
  30,
  (i) => Cosmetic(
    'effect_$i',
    effectNames[i],
    'effect',
    55 + i * 9,
    i < 16 ? 'coins' : 'diamonds',
    Icons.auto_awesome,
    _colors[i % 8],
  ),
);
final frames = List<Cosmetic>.generate(
  12,
  (i) => Cosmetic(
    'frame_$i',
    'Frame ${i + 1}',
    'frame',
    90 + i * 20,
    i < 6 ? 'coins' : 'diamonds',
    Icons.crop_square_rounded,
    _colors[i % 8],
  ),
);
final badges = List<Cosmetic>.generate(
  12,
  (i) => Cosmetic(
    'badge_$i',
    'Badge ${i + 1}',
    'badge',
    0,
    'achievement',
    Icons.workspace_premium_outlined,
    _colors[i % 8],
  ),
);
final cosmetics = <Cosmetic>[
  ...characters,
  ...avatars,
  ...themes,
  ...effects,
  ...frames,
  ...badges,
];
Cosmetic cosmeticById(String id) => cosmetics.firstWhere((e) => e.id == id);

class AchievementSpec {
  const AchievementSpec(
    this.id,
    this.name,
    this.category,
    this.metric,
    this.target,
    this.description,
    this.rewardCoins,
    this.icon,
  );
  final String id, name, category, metric, description;
  final int target, rewardCoins;
  final IconData icon;
}

const _achievementRanks = <String>[
  'First',
  'Curious',
  'Steady',
  'Sharp',
  'Bright',
  'Brilliant',
  'Daring',
  'Masterful',
  'Legendary',
  'Infinite',
];
const _achievementTargets = <int>[1, 3, 5, 10, 20, 35, 50, 100, 250, 500];
const _collectionTargets = <int>[1, 3, 5, 10, 20, 35, 50, 75, 100, 150];
const _explorationTargets = <int>[1, 2, 3, 5, 8, 10, 12, 16, 20, 24];
const _achievementGroups = <(String, String, String, IconData)>[
  ('Gameplay', 'games', 'Spark', Icons.auto_awesome),
  ('Memory', 'memory', 'Memory Keeper', Icons.psychology_outlined),
  ('Math', 'math', 'Number Mind', Icons.calculate_outlined),
  ('Logic', 'logic', 'Pattern Hunter', Icons.extension_outlined),
  ('Speed', 'speed', 'Quick Thinker', Icons.bolt_outlined),
  ('Focus', 'focus', 'Focus Finder', Icons.center_focus_strong_outlined),
  ('Streak', 'streak', 'Streak Keeper', Icons.local_fire_department_outlined),
  (
    'Collection',
    'collection',
    'Collector',
    Icons.collections_bookmark_outlined,
  ),
  ('Exploration', 'distinct', 'Explorer', Icons.explore_outlined),
  ('Scores', 'best', 'Score Chaser', Icons.emoji_events_outlined),
];

String _achievementDescription(String metric, int target) => switch (metric) {
  'games' => 'Play $target games.',
  'memory' => 'Play $target memory games.',
  'math' => 'Play $target math games.',
  'logic' => 'Play $target logic games.',
  'speed' => 'Play $target speed games.',
  'focus' => 'Play $target focus games.',
  'streak' => 'Reach a $target-day streak.',
  'collection' => 'Own $target collection items.',
  'distinct' => 'Try $target different games.',
  'best' => 'Reach $target points in one game.',
  _ => 'Keep playing BrainLoop.',
};

final achievements = <AchievementSpec>[
  for (final (category, metric, noun, icon) in _achievementGroups)
    for (final (index, legacyTarget) in _achievementTargets.indexed)
      AchievementSpec(
        // Keep legacy IDs so earned achievements survive this catalog update.
        '${category.toLowerCase()}_$legacyTarget',
        category == 'Gameplay' && index == 9
            ? 'BrainLoop Legend'
            : '${_achievementRanks[index]} $noun',
        category,
        metric,
        category == 'Collection'
            ? _collectionTargets[index]
            : category == 'Exploration'
            ? _explorationTargets[index]
            : legacyTarget,
        _achievementDescription(
          metric,
          category == 'Collection'
              ? _collectionTargets[index]
              : category == 'Exploration'
              ? _explorationTargets[index]
              : legacyTarget,
        ),
        15 + index * 5,
        icon,
      ),
];

class MissionSpec {
  const MissionSpec(
    this.id,
    this.title,
    this.period,
    this.metric,
    this.target,
    this.coins,
  );
  final String id, title, period, metric;
  final int target, coins;
}

const missions = <MissionSpec>[
  MissionSpec('play_3', 'Play 3 games', 'daily', 'games', 3, 80),
  MissionSpec('win_2', 'Win 2 rounds', 'daily', 'wins', 2, 70),
  MissionSpec('score_500', 'Earn 500 total score', 'daily', 'score', 500, 90),
  MissionSpec(
    'different_2',
    'Play 2 different games',
    'daily',
    'distinct',
    2,
    60,
  ),
  MissionSpec('weekly_40', 'Play 40 games', 'weekly', 'games', 40, 500),
  MissionSpec(
    'weekly_daily',
    'Complete 5 daily challenges',
    'weekly',
    'daily',
    5,
    350,
  ),
  MissionSpec(
    'weekly_score',
    'Earn 5,000 total score',
    'weekly',
    'score',
    5000,
    400,
  ),
];

String levelTitle(int level) {
  if (level >= 100) return 'Legend';
  if (level >= 75) return 'Elite';
  if (level >= 50) return 'Master';
  if (level >= 30) return 'Expert';
  if (level >= 20) return 'Strategist';
  if (level >= 10) return 'Solver';
  if (level >= 5) return 'Thinker';
  return 'Explorer';
}

int levelForXp(int xp) {
  var level = 1;
  var remaining = xp;
  while (remaining >= 100 + level * 40 && level < 1000) {
    remaining -= 100 + level * 40;
    level++;
  }
  return level;
}

int xpIntoLevel(int xp) {
  var remaining = xp;
  for (var i = 1; i < levelForXp(xp); i++) {
    remaining -= 100 + i * 40;
  }
  return remaining;
}
