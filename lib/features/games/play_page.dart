import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:uuid/uuid.dart';

import '../../core/catalog.dart';
import '../../core/data/repository.dart';
import '../../core/design/theme.dart';
import '../../core/design/brain_style.dart';
import '../../core/localization/strings.dart';
import '../../core/state.dart';
import '../../shared/components.dart';
import 'game_logic.dart';

class GameDetailPage extends ConsumerStatefulWidget {
  const GameDetailPage({super.key, required this.gameId});
  final String gameId;
  @override
  ConsumerState<GameDetailPage> createState() => _GameDetailPageState();
}

class _GameDetailPageState extends ConsumerState<GameDetailPage> {
  PlayMode mode = PlayMode.classic;
  GameDifficulty difficulty = GameDifficulty.easy;
  @override
  Widget build(BuildContext context) {
    final game = gameById(widget.gameId);
    ref.watch(
      appProvider.select(
        (state) => (state.profile, state.daily, state.bestScores),
      ),
    );
    final state = ref.read(appProvider);
    final locked = game.wordGame && !supportsWordGames(state.language);
    final modes = game.modes;
    return Scaffold(
      appBar: AppBar(title: Text(game.name)),
      body: PageFrame(
        maxWidth: 700,
        children: [
          BrainCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                CharacterPortrait(
                  item: characters[games.indexOf(game) % characters.length],
                  size: 88,
                ),
                const SizedBox(height: 18),
                Text(
                  game.name,
                  style: Theme.of(context).textTheme.headlineMedium,
                ),
                const SizedBox(height: 8),
                Text(game.description),
                const SizedBox(height: 12),
                Text(
                  'Personal best: ${state.best(game.id)}   •   ${game.area.name.toUpperCase()}',
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.primary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
          if (locked)
            const Padding(
              padding: EdgeInsets.only(top: 18),
              child: Text(
                'A reviewed word dictionary is not available for this language yet. Other games are ready to play.',
              ),
            ),
          const SectionHeading('Mode'),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final value in modes)
                ChoiceChip(
                  label: Text(value.name.toUpperCase()),
                  selected: mode == value,
                  onSelected:
                      value == PlayMode.daily &&
                          state.daily['game_id'] != game.id
                      ? null
                      : (_) => setState(() {
                          mode = value;
                          if (value == PlayMode.daily) {
                            difficulty = GameDifficulty.values.firstWhere(
                              (d) => d.name == state.daily['difficulty'],
                              orElse: () => GameDifficulty.easy,
                            );
                          }
                        }),
                ),
            ],
          ),
          const SectionHeading('Difficulty'),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final value in GameDifficulty.values)
                ChoiceChip(
                  label: Text(value.name.toUpperCase()),
                  selected: difficulty == value,
                  onSelected: mode == PlayMode.daily
                      ? null
                      : (_) => setState(() => difficulty = value),
                ),
            ],
          ),
          const SizedBox(height: 30),
          FilledButton.icon(
            onPressed: locked
                ? null
                : () => context.push(
                    '/play/${game.id}?mode=${mode.name}&difficulty=${difficulty.name}',
                  ),
            icon: const Icon(Icons.play_arrow_rounded),
            label: const Text('Play now'),
          ),
        ],
      ),
    );
  }
}

class PlayPage extends ConsumerStatefulWidget {
  const PlayPage({
    super.key,
    required this.gameId,
    required this.mode,
    required this.difficulty,
  });
  final String gameId;
  final PlayMode mode;
  final GameDifficulty difficulty;
  @override
  ConsumerState<PlayPage> createState() => _PlayPageState();
}

class _PlayPageState extends ConsumerState<PlayPage> {
  late ChallengeFactory factory;
  late Challenge question;
  final input = TextEditingController();
  Timer? clock, previewTimer, reactionTimer;
  DateTime? reactionReadyAt;
  final List<int> taps = [];
  final Set<int> matched = {};
  final List<int> flipped = [];
  final List<String> codeHints = [];
  int round = 0,
      answeredRounds = 0,
      score = 0,
      correct = 0,
      lives = 3,
      seconds = 60,
      token = 0;
  int pairMistakes = 0;
  bool paused = false,
      preview = false,
      ready = false,
      resolving = false,
      finished = false;
  bool pendingResolution = false;
  bool lastCorrect = false;
  String? hint;
  late DateTime started;
  Duration pauseDuration = Duration.zero;
  DateTime? pausedAt;
  int? get totalRounds => GameTuning.rounds(widget.mode);

  @override
  void initState() {
    super.initState();
    final state = ref.read(appProvider);
    final seed = widget.mode == PlayMode.daily
        ? stableHash(
            '${dayKey(DateTime.now())}:${widget.gameId}:${ref.read(repositoryProvider).installationId}',
          )
        : DateTime.now().microsecondsSinceEpoch;
    factory = ChallengeFactory(Random(seed), locale: state.language);
    seconds = GameTuning.seconds(widget.mode, widget.difficulty) ?? 0;
    lives = GameTuning.lives(widget.mode) ?? 0;
    started = DateTime.now();
    unawaited(
      ref.read(repositoryProvider).gameStarted(widget.gameId, widget.mode.name),
    );
    _nextQuestion();
    clock = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted ||
          paused ||
          resolving ||
          finished ||
          GameTuning.seconds(widget.mode, widget.difficulty) == null)
        return;
      if (seconds <= 1) {
        setState(() => seconds = 0);
        _finish();
      } else
        setState(() => seconds--);
    });
  }

  void _nextQuestion() {
    question = factory.make(widget.gameId, widget.difficulty, round: round);
    token++;
    final currentToken = token;
    taps.clear();
    matched.clear();
    flipped.clear();
    codeHints.clear();
    input.clear();
    pairMistakes = 0;
    hint = null;
    ready = false;
    lastCorrect = false;
    reactionReadyAt = null;
    preview = question.preview.isNotEmpty;
    _scheduleRoundTimers(currentToken);
  }

  void _scheduleRoundTimers(int currentToken) {
    previewTimer?.cancel();
    reactionTimer?.cancel();
    if (preview)
      previewTimer = Timer(GameTuning.preview(widget.difficulty), () {
        if (mounted && token == currentToken) setState(() => preview = false);
      });
    if (question.kind == Interaction.reaction && !ready)
      reactionTimer = Timer(
        Duration(milliseconds: 1300 + factory.random.nextInt(1800)),
        () {
          if (mounted && token == currentToken && !finished && !paused)
            setState(() {
              ready = true;
              reactionReadyAt = DateTime.now();
            });
        },
      );
  }

  void _answer(String value, {int bonus = 0}) {
    if (resolving || finished || paused || preview) return;
    final success = question.accepts(value);
    final prefs = ref.read(appProvider).preferences;
    if (prefs['sound'] == 'true')
      unawaited(SystemSound.play(SystemSoundType.click));
    if (prefs['haptics'] == 'true')
      unawaited(
        success
            ? HapticFeedback.selectionClick()
            : HapticFeedback.lightImpact(),
      );
    setState(() {
      resolving = true;
      lastCorrect = success;
      answeredRounds++;
      if (success) {
        correct++;
        score += 100 + widget.difficulty.index * 30 + bonus + (seconds ~/ 5);
      } else if (widget.mode != PlayMode.zen)
        lives--;
    });
    final currentToken = token;
    final reduceMotion = prefs['reduce_motion'] == 'true';
    Future.delayed(reduceMotion ? Duration.zero : BrainTokens.normal, () {
      _resolveAnswer(currentToken);
    });
  }

  void _resolveAnswer(int currentToken) {
    if (!mounted || token != currentToken || finished) return;
    if (paused) {
      pendingResolution = true;
      return;
    }
    pendingResolution = false;
    if ((totalRounds != null && round + 1 >= totalRounds!) ||
        (widget.mode != PlayMode.zen && lives <= 0)) {
      _finish();
      return;
    }
    setState(() {
      round++;
      resolving = false;
      _nextQuestion();
    });
  }

  Future<void> _finish() async {
    if (finished) return;
    setState(() => finished = true);
    clock?.cancel();
    previewTimer?.cancel();
    reactionTimer?.cancel();
    final roundsToFinish = totalRounds;
    final result = GameResult(
      sessionId: const Uuid().v4(),
      gameId: widget.gameId,
      mode: widget.mode.name,
      difficulty: widget.difficulty.name,
      score: score,
      rounds: max(1, answeredRounds),
      correct: correct,
      victory:
          roundsToFinish != null &&
          answeredRounds >= roundsToFinish &&
          (widget.mode == PlayMode.zen || lives > 0) &&
          correct > roundsToFinish / 2,
      previousBest: ref.read(appProvider).best(widget.gameId),
      durationMs: max(
        0,
        (DateTime.now().difference(started) - pauseDuration).inMilliseconds,
      ),
    );
    try {
      await ref.read(appProvider.notifier).record(result);
      if (mounted) context.go('/result', extra: result);
    } catch (error) {
      if (mounted) {
        setState(() => finished = false);
        showFriendlyError(context, error);
      }
    }
  }

  void _tapOrdered(int index) {
    if (resolving || preview || paused) return;
    if (question.prompt.startsWith('Tap every')) {
      final targets = question.answer.split(',').map(int.parse).toSet();
      if (!targets.contains(index)) {
        _answer('wrong');
        return;
      }
      if (taps.contains(index)) return;
      setState(() => taps.add(index));
      if (taps.length == targets.length) _answer(question.answer);
      return;
    }
    if (question.targetWord != null) {
      if (taps.contains(index)) return;
      final word = question.targetWord!;
      if (question.tiles[index] != word[taps.length]) {
        _answer('wrong');
        return;
      }
      setState(() => taps.add(index));
      if (taps.length == word.length) _answer(question.answer);
      return;
    }
    final expected = question.answer.split(',');
    if (taps.length >= expected.length) return;
    if ('$index' != expected[taps.length]) {
      _answer('wrong');
      return;
    }
    setState(() => taps.add(index));
    if (taps.length == expected.length) _answer(question.answer);
  }

  void _flip(int index) {
    if (paused || resolving || flipped.length >= 2 || matched.contains(index))
      return;
    setState(() => flipped.add(index));
    if (flipped.length < 2) return;
    final a = flipped[0], b = flipped[1];
    if (question.tiles[a] == question.tiles[b]) {
      setState(() {
        matched.add(a);
        matched.add(b);
        flipped.clear();
      });
      if (matched.length == question.tiles.length) _answer('all');
    } else {
      pairMistakes++;
      if (widget.mode != PlayMode.zen &&
          pairMistakes >= GameTuning.pairMistakeLimit(widget.difficulty)) {
        _answer('wrong');
        return;
      }
      final currentToken = token;
      Future.delayed(const Duration(milliseconds: 650), () {
        if (mounted && token == currentToken) setState(flipped.clear);
      });
    }
  }

  void _submitCode() {
    final guess = input.text.trim();
    final length = question.answer.length;
    if (!RegExp('^\\d{$length}\$').hasMatch(guess) ||
        guess.split('').toSet().length != length)
      return;
    if (guess == question.answer) {
      _answer(guess);
      return;
    }
    final positions = List.generate(
      length,
      (i) => guess[i] == question.answer[i],
    ).where((e) => e).length;
    final present = guess
        .split('')
        .where((c) => question.answer.contains(c))
        .length;
    setState(() {
      codeHints.add('$guess  ·  $positions in place  ·  $present present');
      input.clear();
    });
    if (codeHints.length >= question.maxAttempts) _answer('wrong');
  }

  Future<void> _buyHint() async {
    if (hint != null ||
        question.kind == Interaction.reaction ||
        question.kind == Interaction.pairs ||
        preview)
      return;
    try {
      await ref.read(appProvider.notifier).buyHint(widget.gameId);
      if (mounted) setState(() => hint = question.answer);
    } catch (error) {
      if (mounted) showFriendlyError(context, error);
    }
  }

  Future<void> _pause() async {
    if (finished || paused) return;
    pausedAt = DateTime.now();
    previewTimer?.cancel();
    reactionTimer?.cancel();
    setState(() => paused = true);
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialog) => AlertDialog(
        title: const Text('Game paused'),
        content: const Text('Take a breath. Your game is safe here.'),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(dialog);
              context.go('/games');
            },
            child: const Text('Quit'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialog),
            child: const Text('Resume'),
          ),
        ],
      ),
    );
    if (mounted && !finished) {
      pauseDuration += DateTime.now().difference(pausedAt!);
      pausedAt = null;
      setState(() => paused = false);
      if (pendingResolution) {
        _resolveAnswer(token);
      } else {
        _scheduleRoundTimers(token);
      }
    }
  }

  @override
  void dispose() {
    token++;
    clock?.cancel();
    previewTimer?.cancel();
    reactionTimer?.cancel();
    input.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final game = gameById(widget.gameId);
    ref.watch(appProvider.select((state) => (state.owned, state.preferences)));
    final player = ref.read(appProvider);
    final effectRow = player.owned
        .where((e) => e['kind'] == 'effect' && e['equipped'] == 1)
        .firstOrNull;
    final effect = effectRow == null
        ? null
        : cosmeticById(effectRow['item_id'] as String);
    final isDesktop = MediaQuery.sizeOf(context).width >= 850;
    return Shortcuts(
      shortcuts: const {
        SingleActivator(LogicalKeyboardKey.escape): _PauseIntent(),
        SingleActivator(LogicalKeyboardKey.space): _PauseIntent(),
        SingleActivator(LogicalKeyboardKey.digit1): _ChooseIntent(0),
        SingleActivator(LogicalKeyboardKey.digit2): _ChooseIntent(1),
        SingleActivator(LogicalKeyboardKey.digit3): _ChooseIntent(2),
        SingleActivator(LogicalKeyboardKey.digit4): _ChooseIntent(3),
      },
      child: Actions(
        actions: {
          _PauseIntent: CallbackAction<_PauseIntent>(
            onInvoke: (_) {
              _pause();
              return null;
            },
          ),
          _ChooseIntent: CallbackAction<_ChooseIntent>(
            onInvoke: (intent) {
              if (question.kind == Interaction.choice &&
                  intent.index < question.options.length) {
                _answer(question.options[intent.index]);
              }
              return null;
            },
          ),
        },
        child: Focus(
          autofocus: true,
          child: Scaffold(
            appBar: AppBar(
              leading: IconButton(
                tooltip: 'Pause and leave',
                icon: const Icon(Icons.close_rounded),
                onPressed: _pause,
              ),
              title: Text(game.name),
              actions: [
                IconButton(
                  tooltip: 'Pause',
                  onPressed: _pause,
                  icon: const Icon(Icons.pause_rounded),
                ),
              ],
            ),
            body: SafeArea(
              child: Center(
                child: ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: isDesktop ? 760 : 600),
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              totalRounds == null
                                  ? 'ROUND ${round + 1} · ENDLESS'
                                  : 'ROUND ${round + 1} / $totalRounds',
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                          if (GameTuning.seconds(
                                widget.mode,
                                widget.difficulty,
                              ) !=
                              null)
                            _Status(Icons.timer_outlined, '${seconds}s'),
                          if (widget.mode != PlayMode.zen) ...[
                            const SizedBox(width: 12),
                            _Status(Icons.favorite_rounded, '$lives'),
                          ],
                          const SizedBox(width: 12),
                          _Status(Icons.stars_rounded, '$score'),
                        ],
                      ),
                      if (totalRounds != null) ...[
                        const SizedBox(height: 12),
                        LinearProgressIndicator(
                          value: (round + 1) / totalRounds!,
                          minHeight: 5,
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ],
                      const SizedBox(height: 36),
                      Stack(
                        alignment: Alignment.center,
                        children: [
                          BrainCard(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 22,
                              vertical: 32,
                            ),
                            child: Column(
                              children: [
                                if (question.kind == Interaction.choice &&
                                    question.ink >= 0)
                                  Text(
                                    question.prompt,
                                    textAlign: TextAlign.center,
                                    style: Theme.of(context)
                                        .textTheme
                                        .headlineLarge
                                        ?.copyWith(
                                          color: _inkColors[question.ink],
                                        ),
                                  )
                                else
                                  Text(
                                    question.prompt,
                                    textAlign: TextAlign.center,
                                    style: Theme.of(context)
                                        .textTheme
                                        .headlineMedium,
                                  ),
                                if (question.subtitle.isNotEmpty)
                                  Padding(
                                    padding: const EdgeInsets.only(top: 12),
                                    child: Text(
                                      question.subtitle,
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                        color: Theme.of(context)
                                            .colorScheme
                                            .onSurfaceVariant,
                                      ),
                                    ),
                                  ),
                                if (question.ink >= 0 &&
                                    player.preferences['color_blind'] == 'true')
                                  Text(
                                    'Ink marker: ${_inkMarkers[question.ink]}',
                                    style: Theme.of(context)
                                        .textTheme
                                        .titleMedium,
                                  ),
                              ],
                            ),
                          ),
                          if (resolving &&
                              lastCorrect &&
                              effect != null &&
                              player.preferences['reduce_effects'] != 'true' &&
                              player.preferences['reduce_motion'] != 'true')
                            IgnorePointer(
                              child: TweenAnimationBuilder<double>(
                                key: ValueKey('effect-$token'),
                                tween: Tween(begin: .45, end: 1.35),
                                duration: BrainTokens.normal,
                                builder: (context, scale, child) =>
                                    Transform.scale(scale: scale, child: child),
                                child: Icon(
                                  _effectIcons[effects.indexOf(effect) %
                                      _effectIcons.length],
                                  size: 65,
                                  color: effect.color,
                                ),
                              ),
                            ),
                        ],
                      ),
                      if (resolving)
                        Padding(
                          padding: const EdgeInsets.only(top: 9),
                          child: Text(
                            lastCorrect
                                ? 'Lovely!'
                                : 'The answer was ${question.kind == Interaction.pairs ? 'the matching pairs' : question.answer}.',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontWeight: FontWeight.w800,
                              color: lastCorrect
                                  ? const Color(0xFF379965)
                                  : Theme.of(context).colorScheme.error,
                            ),
                          ),
                        ),
                      const SizedBox(height: 24),
                      AnimatedSwitcher(
                        duration: player.preferences['reduce_motion'] == 'true'
                            ? Duration.zero
                            : BrainTokens.fast,
                        child: preview
                            ? _previewWidget()
                            : KeyedSubtree(
                                key: ValueKey('$round-${question.kind}'),
                                child: _inputWidget(),
                              ),
                      ),
                      if (hint != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 16),
                          child: BrainCard(
                            child: Text(
                              'Hint: $hint',
                              style: TextStyle(
                                color: Theme.of(context).colorScheme.primary,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                      if (question.kind != Interaction.reaction &&
                          question.kind != Interaction.pairs)
                        Padding(
                          padding: const EdgeInsets.only(top: 22),
                          child: TextButton.icon(
                            onPressed: hint == null && !preview
                                ? _buyHint
                                : null,
                            icon: const Icon(Icons.lightbulb_outline),
                            label: const Text('Reveal hint · 30 coins'),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _previewWidget() {
    if (question.kind == Interaction.ordered && question.tiles.length == 9) {
      return _grid(
        List.generate(9, (i) {
          final order = question.preview.indexOf('$i');
          return order < 0 ? '' : '${order + 1}';
        }),
        null,
        3,
      );
    }
    if (question.prompt == 'Repeat the colors') {
      return BrainCard(
        child: Column(
          children: [
            const Text(
              'MEMORIZE',
              style: TextStyle(letterSpacing: 3, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 18),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              alignment: WrapAlignment.center,
              children: [
                for (final value in question.preview)
                  Semantics(
                    label: ChallengeFactory.colors[int.parse(value)],
                    child: Container(
                      width: 56,
                      height: 56,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: _inkColors[int.parse(value)],
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Text(
                        _inkMarkers[int.parse(value)],
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 27,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
      );
    }
    return BrainCard(
      child: Column(
        children: [
          const Text(
            'MEMORIZE',
            style: TextStyle(letterSpacing: 3, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 18),
          Text(
            question.preview
                .map(
                  (v) => question.kind == Interaction.ordered
                      ? ChallengeFactory.colors[int.parse(v)]
                      : v,
                )
                .join('   '),
            style: Theme.of(context).textTheme.headlineMedium,
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  Widget _inputWidget() => switch (question.kind) {
    Interaction.choice => Wrap(
      spacing: 12,
      runSpacing: 12,
      alignment: WrapAlignment.center,
      children: [
        for (final option in question.options)
          SizedBox(
            width: 145,
            height: 62,
            child: OutlinedButton(
              onPressed: resolving ? null : () => _answer(option),
              child: Text(
                question.ink >= 0 &&
                        ref.read(appProvider).preferences['color_blind'] ==
                            'true'
                    ? '${_inkMarkers[ChallengeFactory.colors.indexOf(option)]}  $option'
                    : option,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
      ],
    ),
    Interaction.gridChoice => _grid(
      question.tiles,
      (index) => _answer('$index'),
      question.columns ?? (question.tiles.length > 16 ? 5 : 4),
    ),
    Interaction.ordered => Column(
      children: [
        if (taps.isNotEmpty)
          Text(
            'Selected ${taps.length} / ${question.answer.split(',').length}',
            style: TextStyle(color: Theme.of(context).colorScheme.primary),
          ),
        const SizedBox(height: 12),
        _grid(question.tiles, _tapOrdered, question.columns ?? 4),
      ],
    ),
    Interaction.pairs => _grid(
      List<String>.generate(
        question.tiles.length,
        (i) => matched.contains(i) || flipped.contains(i)
            ? question.tiles[i]
            : '?',
      ),
      _flip,
      question.columns ?? 3,
    ),
    Interaction.text || Interaction.flash => Column(
      children: [
        TextField(
          controller: input,
          autofocus: true,
          textCapitalization: TextCapitalization.characters,
          textInputAction: TextInputAction.done,
          decoration: const InputDecoration(labelText: 'Your answer'),
          onSubmitted: (_) => _answer(input.text),
        ),
        const SizedBox(height: 12),
        FilledButton(
          onPressed: () => _answer(input.text),
          child: const Text('Check answer'),
        ),
      ],
    ),
    Interaction.code => Column(
      children: [
        TextField(
          controller: input,
          autofocus: true,
          keyboardType: TextInputType.number,
          maxLength: question.answer.length,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          decoration: InputDecoration(
            labelText: '${question.answer.length} unique digits',
          ),
          onSubmitted: (_) => _submitCode(),
        ),
        FilledButton(onPressed: _submitCode, child: const Text('Try code')),
        ...codeHints.map(
          (e) => Padding(padding: const EdgeInsets.all(5), child: Text(e)),
        ),
      ],
    ),
    Interaction.reaction => SizedBox(
      height: 220,
      child: FilledButton(
        style: FilledButton.styleFrom(
          backgroundColor: ready
              ? const Color(0xFF42AC72)
              : const Color(0xFFDA7975),
        ),
        onPressed: () {
          if (!ready) {
            _answer('too_early');
            return;
          }
          final ms = DateTime.now().difference(reactionReadyAt!).inMilliseconds;
          _answer(
            ms <= question.maxAttempts ? 'fast' : 'too_slow',
            bonus: max(0, 500 - ms),
          );
        },
        child: Text(
          ready ? 'TAP!' : 'WAIT…',
          style: Theme.of(context).textTheme.headlineLarge
              ?.copyWith(color: Colors.white),
        ),
      ),
    ),
  };

  Widget _grid(
    List<String> values,
    void Function(int)? onTap,
    int columns,
  ) => LayoutBuilder(
    builder: (context, constraints) {
      final width = min(constraints.maxWidth, 520.0);
      final drawPath =
          onTap != null &&
          question.kind == Interaction.ordered &&
          (question.prompt.startsWith('Connect') ||
              question.prompt.startsWith('Trace'));
      return Center(
        child: SizedBox(
          width: width,
          child: Stack(
            children: [
              if (drawPath && taps.length > 1)
                Positioned.fill(
                  child: IgnorePointer(
                    child: CustomPaint(
                      painter: _ConnectionPainter(
                        selected: List.of(taps),
                        columns: columns,
                        boardWidth: width,
                        color: Theme.of(context).colorScheme.primary
                            .withValues(alpha: .55),
                        rtl: Directionality.of(context) == TextDirection.rtl,
                      ),
                    ),
                  ),
                ),
              GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: values.length,
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: columns,
                  crossAxisSpacing: 9,
                  mainAxisSpacing: 9,
                  childAspectRatio: 1.15,
                ),
                itemBuilder: (context, i) {
                  final selected = taps.contains(i) || matched.contains(i);
                  final colorIndex =
                      onTap != null && question.prompt == 'Repeat the colors'
                      ? ChallengeFactory.colors.indexOf(values[i])
                      : -1;
                  return Semantics(
                    button: onTap != null,
                    label: 'Tile ${i + 1}, ${values[i]}',
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        padding: EdgeInsets.zero,
                        backgroundColor: colorIndex >= 0
                            ? _inkColors[colorIndex]
                            : selected
                            ? Theme.of(context).colorScheme.primaryContainer
                            : null,
                        side: selected
                            ? BorderSide(
                                width: 3,
                                color: Theme.of(context).colorScheme.onSurface,
                              )
                            : null,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(18),
                        ),
                      ),
                      onPressed: onTap == null || resolving
                          ? null
                          : () => onTap(i),
                      child: Text(
                        colorIndex >= 0 ? _inkMarkers[colorIndex] : values[i],
                        style: TextStyle(
                          fontSize: values[i].length > 2 ? 19 : 25,
                          fontWeight: FontWeight.w800,
                          color: colorIndex >= 0 ? Colors.white : null,
                        ),
                      ),
                    ),
                  );
                },
              ),
            ],
          ),
        ),
      );
    },
  );
}

class _ConnectionPainter extends CustomPainter {
  const _ConnectionPainter({
    required this.selected,
    required this.columns,
    required this.boardWidth,
    required this.color,
    required this.rtl,
  });
  final List<int> selected;
  final int columns;
  final double boardWidth;
  final Color color;
  final bool rtl;
  @override
  void paint(Canvas canvas, Size size) {
    const gap = 9.0;
    final cellWidth = (boardWidth - gap * (columns - 1)) / columns;
    final cellHeight = cellWidth / 1.15;
    Offset center(int index) {
      final x = (index % columns) * (cellWidth + gap) + cellWidth / 2;
      return Offset(
        rtl ? boardWidth - x : x,
        (index ~/ columns) * (cellHeight + gap) + cellHeight / 2,
      );
    }

    final path = Path()
      ..moveTo(center(selected.first).dx, center(selected.first).dy);
    for (final index in selected.skip(1)) {
      final point = center(index);
      path.lineTo(point.dx, point.dy);
    }
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(_ConnectionPainter old) => true;
}

class _PauseIntent extends Intent {
  const _PauseIntent();
}

class _ChooseIntent extends Intent {
  const _ChooseIntent(this.index);
  final int index;
}

const _inkColors = [
  Color(0xFFDE5B63),
  Color(0xFF427ECC),
  Color(0xFF3C9E70),
  Color(0xFFD19731),
];
const _inkMarkers = ['●', '◆', '▲', '■'];
const _effectIcons = [
  Icons.auto_awesome,
  Icons.local_fire_department,
  Icons.ac_unit,
  Icons.bolt,
  Icons.color_lens,
  Icons.blur_circular,
  Icons.diamond,
  Icons.local_florist,
];

class _Status extends StatelessWidget {
  const _Status(this.icon, this.value);
  final IconData icon;
  final String value;
  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Icon(icon, size: 17, color: Theme.of(context).colorScheme.primary),
      const SizedBox(width: 4),
      Text(value, style: const TextStyle(fontWeight: FontWeight.w800)),
    ],
  );
}

class ResultPage extends ConsumerWidget {
  const ResultPage({super.key, required this.result});
  final GameResult result;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(
      appProvider.select(
        (state) =>
            (state.bestScores, state.stats, state.unlocked, state.missionRows),
      ),
    );
    final state = ref.read(appProvider);
    final next =
        games[(games.indexWhere((e) => e.id == result.gameId) + 1) %
            games.length];
    return Scaffold(
      body: PageFrame(
        maxWidth: 660,
        children: [
          const SizedBox(height: 30),
          Center(child: Container(
            width: 100, height: 100,
            decoration: BoxDecoration(
              gradient: BrainStyle.gradient(context, BrainStyle.violet),
              borderRadius: BrainStyle.r30,
            ),
            child: const Icon(Icons.auto_awesome_rounded,
              color: BrainStyle.violet, size: 56),
          )),
          const SizedBox(height: 20),
          Center(
            child: Text(
              result.won ? tr(state.language, 'result.won') : tr(state.language, 'result.keep_going'),
              style: Theme.of(context).textTheme.headlineLarge,
            ),
          ),
          const SizedBox(height: 6),
          Center(child: Text(gameById(result.gameId).name)),
          if (result.score > result.previousBest)
            const Padding(
              padding: EdgeInsets.only(top: 10),
              child: Center(
                child: Chip(
                  avatar: Icon(Icons.emoji_events_rounded, size: 18),
                  label: Text('New personal best'),
                ),
              ),
            ),
          const SizedBox(height: 28),
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              gradient: BrainStyle.gradient(context, BrainStyle.violet),
              borderRadius: BrainStyle.r30,
            ),
            child: Column(children: [
              Text('${result.score}', style: Theme.of(context).textTheme.headlineLarge
                ?.copyWith(fontSize: 52, color: BrainStyle.violet)),
              Text(tr(state.language, 'score'),
                style: const TextStyle(fontWeight: FontWeight.w800,
                  letterSpacing: 1)),
              const Divider(height: 30),
              Row(mainAxisAlignment: MainAxisAlignment.spaceAround, children: [
                _ResultStat('Best', '${state.best(result.gameId)}'),
                _ResultStat('XP', '+${result.xp}'),
                _ResultStat('Coins', '+${result.coins}'),
              ]),
            ]),
          ),
          const SizedBox(height: 16),
          BrainCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Your BrainLoop game performance score',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 6),
                Text('${state.brainScore} · Based on recent game scores'),
                const SizedBox(height: 12),
                Text('${result.correct} of ${result.rounds} rounds solved'),
              ],
            ),
          ),
          const SectionHeading('Progress'),
          BrainCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('${state.unlocked.length} achievements unlocked so far'),
                const SizedBox(height: 8),
                ...missions.where((m) => m.period == 'daily').take(2).map((m) {
                  final row = state.missionRows
                      .where((e) => e['spec_id'] == m.id)
                      .firstOrNull;
                  return Text(
                    '${m.title}: ${row?['progress'] ?? 0}/${m.target}',
                  );
                }),
              ],
            ),
          ),
          const SizedBox(height: 24),
          FilledButton(
            onPressed: () => context.go(
              '/play/${result.gameId}?mode=${result.mode}&difficulty=${result.difficulty}',
            ),
            child: const Text('Replay'),
          ),
          const SizedBox(height: 10),
          OutlinedButton(
            onPressed: () => context.go('/game/${next.id}'),
            child: const Text('Next game'),
          ),
          const SizedBox(height: 8),
          TextButton(
            onPressed: () => context.go('/'),
            child: const Text('Home'),
          ),
        ],
      ),
    );
  }
}

class _ResultStat extends StatelessWidget {
  const _ResultStat(this.label, this.value);
  final String label, value;
  @override
  Widget build(BuildContext context) => Column(
    children: [
      Text(value, style: Theme.of(context).textTheme.titleLarge),
      Text(label),
    ],
  );
}
