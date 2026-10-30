import 'dart:math';

import 'package:brainloop/core/catalog.dart';
import 'package:brainloop/features/games/game_logic.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('all 24 games generate valid playable rounds across difficulties', () {
    expect(games.length, 24);
    for (final difficulty in GameDifficulty.values) {
      for (final game in games) {
        for (var seed = 0; seed < 20; seed++) {
          final challenge = ChallengeFactory(Random(seed))
              .make(game.id, difficulty);
          expect(
            challenge.prompt,
            isNotEmpty,
            reason: '${game.id} $difficulty $seed',
          );
          expect(challenge.answer, isNotEmpty);
          expect(challenge.accepts(challenge.answer), isTrue);
          if (challenge.kind == Interaction.choice)
            expect(challenge.options, contains(challenge.answer));
          if (challenge.kind == Interaction.choice) {
            expect(
              challenge.options.toSet().length,
              challenge.options.length,
              reason: '${game.id} options must be unique',
            );
          }
          if (challenge.kind == Interaction.gridChoice) {
            expect(
              int.parse(challenge.answer),
              inInclusiveRange(0, challenge.tiles.length - 1),
            );
          }
          if (challenge.kind == Interaction.ordered) {
            for (final index in challenge.answer.split(',').map(int.parse)) {
              if (challenge.preview.isNotEmpty && challenge.tiles.length == 4) {
                expect(index, inInclusiveRange(0, 3));
              } else {
                expect(index, inInclusiveRange(0, challenge.tiles.length - 1));
              }
            }
          }
          if (challenge.kind == Interaction.pairs) {
            for (final tile in challenge.tiles.toSet()) {
              expect(challenge.tiles.where((e) => e == tile).length, 2);
            }
          }
          if (game.id == 'word_search') {
            final word = challenge.prompt.split(' ').last;
            final selected = challenge.answer
                .split(',')
                .map((i) => challenge.tiles[int.parse(i)])
                .join();
            expect(selected, word);
            final positions = challenge.answer
                .split(',')
                .map(int.parse)
                .toList();
            final step = positions[1] - positions[0];
            expect(step == 1 || step == 5, isTrue);
            expect(positions.last - positions.first, step * (word.length - 1));
            expect(challenge.columns, 5);
          }
          if (game.id == 'path_memory') {
            final route = challenge.answer.split(',').map(int.parse).toList();
            expect(route.toSet().length, route.length);
            for (var i = 1; i < route.length; i++) {
              expect(
                (route[i] ~/ 3 - route[i - 1] ~/ 3).abs() +
                    (route[i] % 3 - route[i - 1] % 3).abs(),
                1,
              );
            }
            expect(route.length, 3 + difficulty.index);
            expect(challenge.columns, 3);
          }
          if (game.id == 'word_builder') {
            expect(challenge.targetWord, isNotNull);
            expect(
              challenge.answer
                  .split(',')
                  .map((i) => challenge.tiles[int.parse(i)])
                  .join(),
              challenge.targetWord,
            );
          }
          if (game.id == 'word_rush') {
            expect(challenge.kind, Interaction.choice);
            expect(challenge.options.length, 4);
          }
          if (game.id == 'code_breaker') {
            expect(challenge.answer.length, difficulty.index >= 3 ? 4 : 3);
            expect(
              challenge.answer.split('').toSet().length,
              challenge.answer.length,
            );
            expect(challenge.maxAttempts, greaterThanOrEqualTo(7));
          }
        }
      }
    }
  });

  test(
    'mode and difficulty rules change actual round, clock and preview behavior',
    () {
      expect(GameTuning.rounds(PlayMode.endless), isNull);
      expect(
        GameTuning.seconds(PlayMode.endless, GameDifficulty.master),
        isNull,
      );
      expect(GameTuning.lives(PlayMode.zen), isNull);
      expect(GameTuning.seconds(PlayMode.zen, GameDifficulty.easy), isNull);
      expect(GameTuning.lives(PlayMode.hardcore), 1);
      expect(
        GameTuning.seconds(PlayMode.hardcore, GameDifficulty.master),
        lessThan(GameTuning.seconds(PlayMode.hardcore, GameDifficulty.easy)!),
      );
      expect(
        GameTuning.preview(GameDifficulty.master),
        lessThan(GameTuning.preview(GameDifficulty.easy)),
      );
      expect(
        GameTuning.pairMistakeLimit(GameDifficulty.master),
        lessThan(GameTuning.pairMistakeLimit(GameDifficulty.easy)),
      );
    },
  );

  test('word games are hidden without a reviewed dictionary', () {
    expect(supportsWordGames('en'), isTrue);
    expect(supportsWordGames('fa'), isFalse);
    expect(supportsWordGames('ar'), isFalse);
  });

  test('catalogs contain unique inventory items and 100 achievements', () {
    expect(cosmetics.map((e) => e.id).toSet().length, cosmetics.length);
    expect(characters.length, 20);
    expect(avatars.length, greaterThanOrEqualTo(50));
    expect(themes.length, 24);
    expect(effects.length, 30);
    expect(achievements.length, 100);
    expect(achievements.map((a) => a.id).toSet().length, 100);
    expect(achievements.map((a) => a.name).toSet().length, 100);
    expect(
      achievements.every((a) => a.description.isNotEmpty && a.rewardCoins > 0),
      isTrue,
    );
    expect(
      achievements
          .where((a) => a.metric == 'distinct')
          .every((a) => a.target <= games.length),
      isTrue,
    );
    expect(
      achievements
          .where((a) => a.metric == 'collection')
          .every((a) => a.target <= cosmetics.length),
      isTrue,
    );
  });
}
