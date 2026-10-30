import 'package:flutter/material.dart';

import '../core/catalog.dart';
import '../core/data/repository.dart';
import '../core/design/theme.dart';
import '../core/design/brain_style.dart';

class BrainCard extends StatelessWidget {
  const BrainCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(20),
    this.onTap,
  });
  final Widget child;
  final EdgeInsets padding;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) => Card(
    child: InkWell(
      borderRadius: BrainTokens.card,
      onTap: onTap,
      child: Padding(padding: padding, child: child),
    ),
  );
}

class SectionHeading extends StatelessWidget {
  const SectionHeading(this.title, {super.key, this.trailing});
  final String title;
  final Widget? trailing;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 28, bottom: 14),
    child: Row(
      children: [
        Expanded(
          child: Text(title, style: Theme.of(context).textTheme.titleLarge),
        ),
        if (trailing != null) trailing!,
      ],
    ),
  );
}

class CurrencyChip extends StatelessWidget {
  const CurrencyChip({super.key, required this.value, required this.diamond});
  final int value;
  final bool diamond;
  @override
  Widget build(BuildContext context) => Semantics(
    label: '${diamond ? 'Diamonds' : 'Coins'}: $value',
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(99),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            diamond ? Icons.diamond_rounded : Icons.toll_rounded,
            size: 17,
            color: diamond ? const Color(0xFF7B72DA) : const Color(0xFFD99037),
          ),
          const SizedBox(width: 5),
          Text('$value', style: const TextStyle(fontWeight: FontWeight.w800)),
        ],
      ),
    ),
  );
}

class CharacterPortrait extends StatelessWidget {
  const CharacterPortrait({super.key, required this.item, this.size = 72});
  final Cosmetic item;
  final double size;
  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      color: item.color.withValues(alpha: .14),
      borderRadius: BorderRadius.circular(size * .32),
    ),
    child: item.kind == 'character'
        ? RepaintBoundary(
            child: CustomPaint(
              painter: _CharacterPainter(
                int.parse(item.id.split('_').last),
                item.color,
              ),
            ),
          )
        : Icon(item.icon, size: size * .48, color: item.color),
  );
}

/// Collectible preview card used by the Shop grid and item detail sheet.
/// Deliberately drawn with widgets and CustomPainter, not screenshot assets.
class CollectibleArtwork extends StatelessWidget {
  const CollectibleArtwork({super.key, required this.item,
    this.height = 124, this.portraitSize = 92});
  final Cosmetic item;
  final double height;
  final double portraitSize;

  @override
  Widget build(BuildContext context) => Container(
    height: height,
    width: double.infinity,
    clipBehavior: Clip.antiAlias,
    decoration: BoxDecoration(
      gradient: BrainStyle.gradient(context, item.color),
      borderRadius: BrainStyle.r18,
    ),
    child: Stack(alignment: Alignment.center, children: [
      PositionedDirectional(top: 10, start: 12,
        child: Icon(Icons.auto_awesome_rounded, size: 13,
          color: item.color.withValues(alpha: .52))),
      PositionedDirectional(bottom: 14, end: 22,
        child: Icon(Icons.star_rounded, size: 16,
          color: item.color.withValues(alpha: .36))),
      PositionedDirectional(top: -18, end: -8,
        child: Container(width: 86, height: 86,
          decoration: BoxDecoration(shape: BoxShape.circle,
            color: item.color.withValues(alpha: .07)))),
      CharacterPortrait(item: item, size: portraitSize),
    ]),
  );
}

class PlayerPortrait extends StatelessWidget {
  const PlayerPortrait({super.key, required this.player, this.size = 76});
  final AppSnapshot player;
  final double size;
  @override
  Widget build(BuildContext context) {
    final character = cosmeticById(
      player.profile['character_id'] as String? ?? 'character_0',
    );
    final avatar = cosmeticById(
      player.profile['avatar_id'] as String? ?? 'avatar_0',
    );
    final frame = player.owned
        .where((e) => e['kind'] == 'frame' && e['equipped'] == 1)
        .firstOrNull;
    final borderColor = frame == null
        ? Colors.transparent
        : cosmeticById(frame['item_id'] as String).color;
    return SizedBox(
      width: size + 12,
      height: size + 12,
      child: Stack(
        children: [
          Container(
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(size * .35),
              border: Border.all(color: borderColor, width: 3),
            ),
            child: CharacterPortrait(item: character, size: size),
          ),
          Positioned(
            right: 0,
            bottom: 0,
            child: Container(
              width: size * .36,
              height: size * .36,
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.surface,
                borderRadius: BorderRadius.circular(99),
                border: Border.all(
                  color: Theme.of(context).colorScheme.outlineVariant,
                ),
              ),
              child: Icon(avatar.icon, color: avatar.color, size: size * .2),
            ),
          ),
        ],
      ),
    );
  }
}

class _CharacterPainter extends CustomPainter {
  const _CharacterPainter(this.index, this.color);
  final int index;
  final Color color;
  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 100, size.height / 100);
    final main = Paint()..color = color;
    final light = Paint()..color = Color.lerp(color, Colors.white, .38)!;
    final dark = Paint()..color = Color.lerp(color, Colors.black, .27)!;
    final eyes = Paint()..color = const Color(0xFF25304A);
    final bodyShape = index % 4;
    if (index % 5 == 0) {
      canvas.drawOval(const Rect.fromLTWH(19, 10, 20, 33), dark);
      canvas.drawOval(const Rect.fromLTWH(61, 10, 20, 33), dark);
    } else if (index % 5 == 1) {
      canvas.drawCircle(const Offset(28, 25), 13, dark);
      canvas.drawCircle(const Offset(72, 25), 13, dark);
    } else if (index % 5 == 2) {
      final antenna = Paint()
        ..color = dark.color
        ..strokeWidth = 5
        ..strokeCap = StrokeCap.round;
      canvas.drawLine(const Offset(50, 25), const Offset(50, 12), antenna);
      canvas.drawCircle(const Offset(50, 11), 7, light);
    } else if (index % 5 == 3) {
      canvas.drawOval(const Rect.fromLTWH(24, 12, 14, 27), main);
      canvas.drawOval(const Rect.fromLTWH(62, 12, 14, 27), main);
    } else {
      canvas.drawCircle(const Offset(26, 30), 11, light);
      canvas.drawCircle(const Offset(74, 30), 11, light);
    }
    if (bodyShape == 0)
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(18, 24, 64, 63),
          const Radius.circular(25),
        ),
        main,
      );
    else if (bodyShape == 1)
      canvas.drawOval(const Rect.fromLTWH(16, 23, 68, 66), main);
    else if (bodyShape == 2) {
      final path = Path()
        ..moveTo(50, 17)
        ..quadraticBezierTo(90, 28, 84, 77)
        ..quadraticBezierTo(52, 99, 16, 77)
        ..quadraticBezierTo(9, 31, 50, 17);
      canvas.drawPath(path, main);
    } else
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(16, 27, 68, 57),
          const Radius.circular(18),
        ),
        main,
      );
    canvas.drawOval(const Rect.fromLTWH(28, 39, 44, 36), light);
    final eyeRadius = index % 3 == 0 ? 3.5 : 2.7;
    canvas.drawCircle(const Offset(40, 52), eyeRadius, eyes);
    canvas.drawCircle(const Offset(60, 52), eyeRadius, eyes);
    if (index.isEven) {
      final smile = Path()
        ..moveTo(45, 62)
        ..quadraticBezierTo(50, 68, 55, 62);
      canvas.drawPath(
        smile,
        Paint()
          ..color = eyes.color
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..strokeCap = StrokeCap.round,
      );
    } else
      canvas.drawCircle(const Offset(50, 63), 2, eyes);
    canvas.drawCircle(
      const Offset(29, 61),
      3,
      Paint()..color = const Color(0x80EC809B),
    );
    canvas.drawCircle(
      const Offset(71, 61),
      3,
      Paint()..color = const Color(0x80EC809B),
    );
    // Distinctive wearable silhouette details are keyed by the existing
    // collectible ID; these do not change saved user ownership records.
    final stroke = Paint()..color = dark.color
      ..strokeWidth = 4..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    final shine = Paint()..color = light.color;
    switch (index % 10) {
      case 0: // headphone band
        canvas.drawArc(const Rect.fromLTWH(21, 14, 58, 53), 3.1, 3.1,
          false, stroke);
        canvas.drawRRect(RRect.fromRectAndRadius(
          const Rect.fromLTWH(17, 46, 10, 21), const Radius.circular(4)), dark);
        canvas.drawRRect(RRect.fromRectAndRadius(
          const Rect.fromLTWH(73, 46, 10, 21), const Radius.circular(4)), dark);
      case 1: // starry hair clip
        final star = Path()..moveTo(67, 22)..lineTo(70, 28)
          ..lineTo(77, 29)..lineTo(72, 34)..lineTo(73, 41)
          ..lineTo(67, 37)..lineTo(61, 40)..lineTo(62, 33)
          ..lineTo(57, 29)..lineTo(64, 28)..close();
        canvas.drawPath(star, Paint()..color = const Color(0xFFFFD675));
      case 2: // robot chest display
        canvas.drawRRect(RRect.fromRectAndRadius(
          const Rect.fromLTWH(39, 77, 22, 9), const Radius.circular(4)), dark);
        canvas.drawCircle(const Offset(45, 81), 2, shine);
        canvas.drawCircle(const Offset(54, 81), 2, shine);
      case 3: // beret
        canvas.drawOval(const Rect.fromLTWH(22, 18, 60, 19), dark);
        canvas.drawOval(const Rect.fromLTWH(26, 14, 50, 18), main);
        canvas.drawCircle(const Offset(55, 16), 5, light);
      case 4: // hero cape
        canvas.drawLine(const Offset(24, 73), const Offset(14, 94), stroke);
        canvas.drawLine(const Offset(76, 73), const Offset(86, 94), stroke);
      case 5: // crown
        final crown = Path()..moveTo(29, 30)..lineTo(27, 14)
          ..lineTo(39, 22)..lineTo(50, 10)..lineTo(62, 22)
          ..lineTo(75, 14)..lineTo(71, 30)..close();
        canvas.drawPath(crown, Paint()..color = const Color(0xFFFFC962));
      case 6: // leaf accessory
        canvas.drawOval(const Rect.fromLTWH(64, 18, 22, 11),
          Paint()..color = const Color(0xFF54C6A0));
        canvas.drawLine(const Offset(63, 30), const Offset(79, 22), stroke);
      case 7: // cozy scarf
        canvas.drawArc(const Rect.fromLTWH(23, 67, 54, 21), 0, 3.14,
          false, Paint()..color = dark.color..strokeWidth = 7
            ..style = PaintingStyle.stroke);
      case 8: // visor
        canvas.drawRRect(RRect.fromRectAndRadius(
          const Rect.fromLTWH(30, 47, 40, 15), const Radius.circular(7)),
          Paint()..color = const Color(0xAA50C1E9));
        canvas.drawLine(const Offset(36, 51), const Offset(63, 51),
          Paint()..color = Colors.white70..strokeWidth = 2);
      case 9: // comet badge
        canvas.drawCircle(const Offset(65, 78), 6,
          Paint()..color = const Color(0xFFFFD168));
        canvas.drawLine(const Offset(62, 74), const Offset(51, 69), stroke);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _CharacterPainter oldDelegate) =>
      oldDelegate.index != index || oldDelegate.color != color;
}

class GameCard extends StatelessWidget {
  const GameCard({super.key, required this.game, required this.best,
    required this.onTap, this.favorite = false, this.onFavorite,
    this.compact = false});
  final GameSpec game;
  final int best;
  final bool favorite, compact;
  final VoidCallback onTap;
  final VoidCallback? onFavorite;

  @override
  Widget build(BuildContext context) {
    final hue = BrainStyle.categoryColor(game.area.name);
    final muted = BrainStyle.mutedText(context);
    return Semantics(
      button: true,
      label: '${game.name}, ${game.area.name}, personal best $best',
      child: Container(
        decoration: BoxDecoration(
          gradient: BrainStyle.gradient(context, hue),
          borderRadius: BrainStyle.r24,
          boxShadow: BrainStyle.shadow(context),
          border: Border.all(color: hue.withValues(alpha: .06)),
        ),
        child: Material(
          color: Colors.transparent,
          borderRadius: BrainStyle.r24,
          child: InkWell(
            onTap: onTap,
            borderRadius: BrainStyle.r24,
            child: Padding(
              padding: EdgeInsets.all(compact ? 12 : 16),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    BrainArtwork(icon: game.icon, color: hue,
                      size: compact ? 62 : 75),
                    if (!compact) const SizedBox(width: 9),
                    if (!compact) Expanded(child: _details(context, muted, hue)),
                    if (onFavorite != null) IconButton(
                      visualDensity: VisualDensity.compact,
                      tooltip: favorite ? 'Remove favorite' : 'Add favorite',
                      onPressed: onFavorite,
                      icon: Icon(favorite ? Icons.favorite_rounded
                        : Icons.favorite_border_rounded,
                        color: favorite ? hue : muted, size: 22),
                    ),
                  ]),
                  if (compact) ...[
                    const SizedBox(height: 7),
                    _details(context, muted, hue),
                  ],
                  const SizedBox(height: 12),
                  Container(
                    height: 36,
                    padding: const EdgeInsetsDirectional.only(start: 10, end: 5),
                    decoration: BoxDecoration(
                      color: Theme.of(context).colorScheme.surface.withValues(alpha: .88),
                      borderRadius: const BorderRadius.all(Radius.circular(24)),
                    ),
                    child: Row(children: [
                      const Icon(Icons.emoji_events_rounded,
                        color: BrainStyle.gold, size: 18),
                      const SizedBox(width: 6),
                      Text('Best', style: TextStyle(color: muted, fontSize: 12)),
                      const SizedBox(width: 5),
                      Expanded(child: Text('$best', maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: hue, fontWeight: FontWeight.w800,
                          fontSize: 14))),
                      Container(width: 28, height: 28, decoration: BoxDecoration(
                        color: BrainStyle.tint(context, hue), shape: BoxShape.circle),
                        child: const Icon(Icons.chevron_right_rounded, size: 18)),
                    ]),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _details(BuildContext context, Color muted, Color hue) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    mainAxisSize: MainAxisSize.min,
    children: [
      Text(game.name, maxLines: 1, overflow: TextOverflow.ellipsis,
        style: Theme.of(context).textTheme.titleMedium?.copyWith(fontSize: 14)),
      const SizedBox(height: 3),
      Text(game.description, maxLines: compact ? 1 : 2,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(color: muted, fontSize: 11.5)),
      const SizedBox(height: 5),
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(color: hue.withValues(alpha: .1),
          borderRadius: BorderRadius.circular(12)),
        child: Text(game.area.name, style: TextStyle(fontSize: 11,
          color: hue, fontWeight: FontWeight.w700)),
      ),
    ],
  );
}

class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
    this.action,
  });
  final IconData icon;
  final String title, message;
  final Widget? action;
  @override
  Widget build(BuildContext context) => Center(
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 320),
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 46, color: Theme.of(context).colorScheme.primary),
            const SizedBox(height: 16),
            Text(
              title,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 6),
            Text(message, textAlign: TextAlign.center),
            if (action != null)
              Padding(padding: const EdgeInsets.only(top: 16), child: action!),
          ],
        ),
      ),
    ),
  );
}

class ProgressRing extends StatelessWidget {
  const ProgressRing({
    super.key,
    required this.value,
    required this.label,
    this.size = 78,
  });
  final double value, size;
  final String label;
  @override
  Widget build(BuildContext context) => SizedBox(
    width: size,
    height: size,
    child: Stack(
      alignment: Alignment.center,
      children: [
        CircularProgressIndicator(
          value: value.clamp(0.0, 1.0).toDouble(),
          strokeWidth: 6,
          backgroundColor: Theme.of(context)
              .colorScheme
              .surfaceContainerHighest,
        ),
        Text(label, style: const TextStyle(fontWeight: FontWeight.w800)),
      ],
    ),
  );
}

class PageFrame extends StatelessWidget {
  const PageFrame({super.key, required this.children, this.maxWidth = 1120});
  final List<Widget> children;
  final double maxWidth;
  @override
  Widget build(BuildContext context) => SafeArea(
    child: Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 20, 16, 110),
          children: children,
        ),
      ),
    ),
  );
}

void showFriendlyError(BuildContext context, Object error) {
  final message = switch (error) {
    _ when error.runtimeType.toString() == 'InsufficientFunds' =>
      'Not enough currency yet. Play games to earn more.',
    _ when error.runtimeType.toString() == 'AlreadyOwned' =>
      'You already own this item.',
    _ => 'Something went wrong. Please try again.',
  };
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
}
