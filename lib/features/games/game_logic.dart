import 'dart:math';

import '../../core/catalog.dart';

enum Interaction {
  choice,
  gridChoice,
  ordered,
  pairs,
  text,
  flash,
  reaction,
  code,
}

class Challenge {
  const Challenge({
    required this.kind,
    required this.prompt,
    required this.answer,
    this.options = const [],
    this.tiles = const [],
    this.preview = const [],
    this.subtitle = '',
    this.ink = -1,
    this.maxAttempts = 6,
    this.targetWord,
    this.columns,
  });
  final Interaction kind;
  final String prompt, answer, subtitle;
  final List<String> options, tiles, preview;
  final int ink;
  final int maxAttempts;
  final String? targetWord;
  final int? columns;
  bool accepts(String response) =>
      response.trim().toLowerCase() == answer.toLowerCase();
}

/// The runtime and challenge factory share these rules. Null means that the
/// mode has no round or clock limit, so the UI never advertises a fake mode.
abstract final class GameTuning {
  static int? rounds(PlayMode mode) => mode == PlayMode.endless ? null : 5;
  static int? seconds(PlayMode mode, GameDifficulty difficulty) =>
      switch (mode) {
        PlayMode.zen || PlayMode.endless => null,
        PlayMode.hardcore => max(25, 45 - difficulty.index * 5),
        PlayMode.daily => max(45, 75 - difficulty.index * 5),
        _ => max(35, 60 - difficulty.index * 5),
      };
  static int? lives(PlayMode mode) => switch (mode) {
    PlayMode.zen => null,
    PlayMode.hardcore => 1,
    _ => 3,
  };
  static Duration preview(GameDifficulty difficulty) =>
      Duration(milliseconds: max(750, 2200 - difficulty.index * 300));
  static int pairMistakeLimit(GameDifficulty difficulty) =>
      max(2, 6 - difficulty.index);
}

class WordPack {
  const WordPack(this.words);
  final List<String> words;
}

abstract class DictionaryProvider {
  WordPack? forLocale(String locale);
}

class BundledDictionary implements DictionaryProvider {
  const BundledDictionary();
  static const _english = <String>[
    'BRAIN',
    'CLOUD',
    'SMILE',
    'LIGHT',
    'WATER',
    'DREAM',
    'MUSIC',
    'PLANT',
    'SPACE',
    'HEART',
    'RIVER',
    'COLOR',
    'STARS',
    'HAPPY',
    'FOCUS',
    'STONE',
    'OCEAN',
    'GREEN',
    'TRAIN',
    'SOLVE',
    'PUZZLE',
    'BRIGHT',
    'ORANGE',
    'MOSAIC',
    'MAGNET',
    'PLANET',
    'GARDEN',
    'FRIEND',
    'CANDLE',
    'SHADOW',
    'BREEZE',
    'MARBLE',
    'HARMONY',
    'JOURNEY',
    'BALANCE',
    'GLIMMER',
    'EXPLORE',
    'PAPER',
    'APPLE',
    'PEARL',
    'SPARK',
    'ROBOT',
  ];
  @override
  WordPack? forLocale(String locale) =>
      locale == 'en' ? const WordPack(_english) : null;
}

bool supportsWordGames(String locale) =>
    const BundledDictionary().forLocale(locale) != null;

class ChallengeFactory {
  ChallengeFactory(
    this.random, {
    this.dictionary = const BundledDictionary(),
    this.locale = 'en',
  });
  final Random random;
  final DictionaryProvider dictionary;
  final String locale;
  int pick(int max) => random.nextInt(max);
  static const shapes = <String>['●', '◆', '▲', '■', '★', '⬢'];
  static const colors = <String>['Red', 'Blue', 'Green', 'Amber'];
  static const emojis = <String>['🍋', '🌿', '☀️', '🌙', '🎵', '💎', '🌸', '⚡'];

  Challenge make(String id, GameDifficulty difficulty, {int round = 0}) {
    final d = difficulty.index;
    switch (id) {
      case 'pattern':
        final a = pick(shapes.length),
            b = (pick(shapes.length - 1) + a + 1) % shapes.length;
        final pattern = [a, b, a, b, a];
        return Challenge(
          kind: Interaction.choice,
          prompt: '${pattern.map((i) => shapes[i]).join('   ')}   ?',
          subtitle: 'Which shape comes next?',
          answer: shapes[b],
          options: _shuffle(shapes.take(4 + (d ~/ 2)).toList()..add(shapes[b]))
              .toSet()
              .toList(),
        );
      case 'sequence':
        final start = 2 + pick(12 + d * 6), step = 2 + pick(4 + d * 3);
        final geometric = d >= 3 && pick(2) == 0;
        final seq = List<int>.generate(
          4,
          (i) => geometric ? start * (1 << i) : start + step * i,
        );
        final answer = geometric ? start * 16 : start + step * 4;
        return _numberChoice(
          'What comes next?  ${seq.join(' · ')} · ?',
          answer,
          3 + d,
        );
      case 'math_rush':
        final a = 2 + pick(10 + d * 12), b = 2 + pick(10 + d * 9);
        final multiply = d >= 2 && pick(3) == 0;
        return _numberChoice(
          'Solve: $a ${multiply ? '×' : '+'} $b',
          multiply ? a * b : a + b,
          2 + d,
        );
      case 'missing':
        final x = 3 + pick(8 + d * 7), y = 2 + pick(9 + d * 6);
        final result = x + y;
        return _numberChoice(
          'Complete the grid\n$x     +     ?\n────────\n$result',
          y,
          2 + d,
        );
      case 'memory_cards':
        final count = 3 + (d ~/ 2);
        final values = _shuffle(emojis.toList()).take(count).toList();
        return Challenge(
          kind: Interaction.pairs,
          prompt: 'Find all matching pairs',
          subtitle: 'Tap two cards to reveal them',
          answer: 'all',
          tiles: _shuffle([...values, ...values]),
          columns: count >= 4 ? 4 : 3,
        );
      case 'flash':
        final digits = List<String>.generate(3 + d, (_) => '${pick(9) + 1}');
        return Challenge(
          kind: Interaction.flash,
          prompt: 'Remember the digits',
          subtitle: 'Watch closely, then type the sequence',
          answer: digits.join(),
          preview: digits,
        );
      case 'color_recall':
        final sequence = List<String>.generate(3 + d, (_) => '${pick(4)}');
        return Challenge(
          kind: Interaction.ordered,
          prompt: 'Repeat the colors',
          subtitle: 'Watch the sequence, then tap in order',
          answer: sequence.join(','),
          preview: sequence,
          tiles: colors,
          columns: 4,
        );
      case 'path_memory':
        final positions = _adjacentPath(3 + d);
        return Challenge(
          kind: Interaction.ordered,
          prompt: 'Trace the hidden path',
          subtitle: 'Remember the numbered cells',
          answer: positions.join(','),
          preview: positions.map((e) => '$e').toList(),
          tiles: List<String>.generate(9, (i) => '$i'),
          columns: 3,
        );
      case 'word_builder':
        final word = _word(minLength: d >= 3 ? 6 : 5);
        final letters = _shuffle(word.split(''));
        final used = <int>{};
        final order = <int>[];
        for (final letter in word.split('')) {
          final index = List<int>.generate(
            letters.length,
            (i) => i,
          ).firstWhere((i) => !used.contains(i) && letters[i] == letter);
          used.add(index);
          order.add(index);
        }
        return Challenge(
          kind: Interaction.ordered,
          prompt: 'Build a word from these letters',
          subtitle: 'Starts with ${word[0]} · ${word.length} letters',
          tiles: letters,
          answer: order.join(','),
          targetWord: word,
        );
      case 'word_search':
        final word = _word(minLength: 5, maxLength: 5);
        final vertical = d >= 3 && pick(2) == 0;
        final fixedLine = pick(5);
        final grid = List<String>.generate(25, (_) {
          var letter = String.fromCharCode(65 + pick(26));
          while (letter == word[0]) {
            letter = String.fromCharCode(65 + pick(26));
          }
          return letter;
        });
        final positions = <int>[];
        for (var i = 0; i < word.length; i++) {
          final pos = vertical ? i * 5 + fixedLine : fixedLine * 5 + i;
          grid[pos] = word[i];
          positions.add(pos);
        }
        return Challenge(
          kind: Interaction.ordered,
          prompt: 'Find $word',
          subtitle: vertical
              ? 'Tap its letters from top to bottom'
              : 'Tap its letters from left to right',
          answer: positions.join(','),
          tiles: grid,
          columns: 5,
        );
      case 'anagram':
        final word = _word(minLength: d >= 3 ? 6 : 5);
        return Challenge(
          kind: Interaction.text,
          prompt: 'Unscramble the word',
          subtitle: _shuffle(word.split('')).join('   '),
          answer: word,
        );
      case 'word_rush':
        final word = _word(minLength: d >= 3 ? 6 : 5);
        final index = 1 + pick(word.length - 2);
        final answer = word[index];
        final letters = <String>{answer};
        while (letters.length < 4) {
          letters.add(String.fromCharCode(65 + pick(26)));
        }
        return Challenge(
          kind: Interaction.choice,
          prompt:
              'Complete the word: ${word.substring(0, index)}_${word.substring(index + 1)}',
          subtitle: 'Choose the missing letter quickly',
          answer: answer,
          options: _shuffle(letters.toList()),
        );
      case 'odd_one':
        final main = shapes[pick(shapes.length)],
            other =
                shapes[(shapes.indexOf(main) + 1 + pick(shapes.length - 1)) %
                    shapes.length];
        final index = pick(16 + d * 4);
        return Challenge(
          kind: Interaction.gridChoice,
          prompt: 'Spot the odd shape',
          answer: '$index',
          tiles: List<String>.generate(
            16 + d * 4,
            (i) => i == index ? other : main,
          ),
        );
      case 'shape_logic':
        final first = pick(shapes.length), step = 1 + pick(2 + d ~/ 2);
        final series = List<String>.generate(
          4,
          (i) => shapes[(first + step * i) % shapes.length],
        );
        return Challenge(
          kind: Interaction.choice,
          prompt: '${series.join('   ')}   ?',
          subtitle: 'Complete the shape rule',
          answer: shapes[(first + step * 4) % shapes.length],
          options: shapes,
        );
      case 'rotation':
        const arrows = ['↑', '→', '↓', '←'];
        final start = pick(4), turns = 1 + pick(1 + d);
        return Challenge(
          kind: Interaction.choice,
          prompt: '${arrows[start]}  rotated ${turns * 90}° clockwise = ?',
          answer: arrows[(start + turns) % 4],
          options: arrows,
        );
      case 'connect':
        final nodes = _shuffle(
          List<String>.generate(4 + d ~/ 2, (i) => '${i + 1}'),
        );
        final path = List<int>.generate(
          nodes.length,
          (i) => nodes.indexOf('${i + 1}'),
        );
        return Challenge(
          kind: Interaction.ordered,
          prompt: 'Connect the numbers in order',
          subtitle: 'Tap 1 → ${nodes.length}',
          answer: path.join(','),
          tiles: nodes,
          columns: nodes.length <= 4 ? 2 : 3,
        );
      case 'focus_tap':
        final count = 12 + d * 4, target = emojis[pick(emojis.length)];
        final other = emojis[(emojis.indexOf(target) + 1) % emojis.length];
        final tiles = List<String>.generate(
          count,
          (i) => i % 4 == 0 ? target : other,
        );
        final mixed = _shuffle(tiles);
        final indices = <int>[
          for (var i = 0; i < mixed.length; i++)
            if (mixed[i] == target) i,
        ];
        return Challenge(
          kind: Interaction.ordered,
          prompt: 'Tap every $target',
          subtitle: 'Avoid the other symbol',
          answer: indices.join(','),
          tiles: mixed,
          columns: d >= 3 ? 5 : 4,
        );
      case 'reaction':
        return Challenge(
          kind: Interaction.reaction,
          prompt: 'Wait for green',
          subtitle: 'Tap in under ${900 - d * 120} ms when the color changes',
          answer: 'fast',
          maxAttempts: 900 - d * 120,
        );
      case 'color_match':
        final word = pick(4), ink = (word + 1 + pick(3)) % 4;
        return Challenge(
          kind: Interaction.choice,
          prompt: colors[word].toUpperCase(),
          subtitle: 'Select the INK color, not the word',
          answer: colors[ink],
          options: colors,
          ink: ink,
        );
      case 'mental_math':
        final a = 5 + pick(12 + d * 10),
            b = 3 + pick(9 + d * 5),
            c = 2 + pick(7 + d * 4);
        return _numberChoice('Work it out: $a + $b − $c', a + b - c, 3 + d);
      case 'code_breaker':
        final length = d >= 3 ? 4 : 3;
        final digits = _shuffle(List<String>.generate(10, (i) => '$i'))
            .take(length)
            .join();
        return Challenge(
          kind: Interaction.code,
          prompt: 'Crack the $length-digit code',
          subtitle:
              'Digits are unique · sum = ${digits.split('').map(int.parse).reduce((a, b) => a + b)} · ${9 - d ~/ 2} tries',
          answer: digits,
          maxAttempts: 9 - d ~/ 2,
        );
      case 'riddle':
        const riddles = <(String, String, List<String>)>[
          (
            'All roses are flowers. Some flowers fade. Must all roses fade?',
            'Cannot tell',
            ['Yes', 'No', 'Cannot tell'],
          ),
          (
            'A clock shows 3:00. What is the angle between the hands?',
            '90°',
            ['45°', '90°', '180°', '0°'],
          ),
          (
            'Three boxes: one has apples, one oranges, one both. All labels are wrong. What is the fewest fruit you need to inspect?',
            '1',
            ['1', '2', '3'],
          ),
          (
            'If yesterday was Monday, what day is tomorrow?',
            'Wednesday',
            ['Tuesday', 'Wednesday', 'Thursday'],
          ),
          (
            'Two mothers and two daughters share three apples equally. How many people?',
            '3',
            ['3', '4', '5'],
          ),
        ];
        final (prompt, answer, options) = riddles[pick(riddles.length)];
        return Challenge(
          kind: Interaction.choice,
          prompt: prompt,
          answer: answer,
          options: options,
        );
      case 'sort':
        var next = 1 + pick(4);
        final orderedNumbers = List<int>.generate(4 + d ~/ 2, (_) {
          next += 2 + pick(5);
          return next;
        });
        final numbers = _shuffle(orderedNumbers);
        final ordered = List<int>.from(numbers)..sort();
        return Challenge(
          kind: Interaction.ordered,
          prompt: 'Tap numbers from smallest to largest',
          answer: ordered.map((n) => numbers.indexOf(n)).join(','),
          tiles: numbers.map((n) => '$n').toList(),
        );
      case 'boss':
        const mixed = [
          'pattern',
          'math_rush',
          'odd_one',
          'color_match',
          'sequence',
          'rotation',
          'riddle',
          'sort',
          'focus_tap',
        ];
        return make(
          mixed[(round + pick(mixed.length)) % mixed.length],
          difficulty,
          round: round,
        );
      default:
        throw ArgumentError.value(id, 'id', 'Unknown game');
    }
  }

  List<int> _adjacentPath(int length) {
    final path = <int>[pick(9)];
    bool grow() {
      if (path.length == length) return true;
      final current = path.last;
      final neighbors = <int>[
        if (current ~/ 3 > 0) current - 3,
        if (current ~/ 3 < 2) current + 3,
        if (current % 3 > 0) current - 1,
        if (current % 3 < 2) current + 1,
      ];
      for (final next in _shuffle(neighbors)) {
        if (path.contains(next)) continue;
        path.add(next);
        if (grow()) return true;
        path.removeLast();
      }
      return false;
    }

    if (!grow()) throw StateError('No path generated');
    return path;
  }

  String _word({int minLength = 5, int? maxLength}) {
    final pack = dictionary.forLocale(locale);
    if (pack == null || pack.words.isEmpty)
      throw StateError('No dictionary for $locale');
    final eligible = pack.words
        .where(
          (word) =>
              word.length >= minLength &&
              (maxLength == null || word.length <= maxLength),
        )
        .toList();
    if (eligible.isEmpty) throw StateError('No eligible words for $locale');
    return eligible[pick(eligible.length)];
  }

  Challenge _numberChoice(String prompt, int answer, int spread) {
    final distractors = <int>{answer};
    while (distractors.length < 4) {
      final offset = 1 + pick(spread * 3);
      distractors.add(answer + (pick(2) == 0 ? offset : -offset));
    }
    return Challenge(
      kind: Interaction.choice,
      prompt: prompt,
      answer: '$answer',
      options: _shuffle(distractors.map((n) => '$n').toList()),
    );
  }

  List<T> _shuffle<T>(List<T> values) => values..shuffle(random);
}
