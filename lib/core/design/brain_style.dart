import 'package:flutter/material.dart';

/// Shared visual primitives for the BrainLoop reference design. All colours
/// have a dark-mode counterpart and remain legible at increased text scale.
class BrainStyle {
  static const violet = Color(0xFF7155EF);
  static const blue = Color(0xFF438BEF);
  static const ink = Color(0xFF171B30);
  static const muted = Color(0xFF747C98);
  static const gold = Color(0xFFF4B42F);
  static const r18 = BorderRadius.all(Radius.circular(18));
  static const r24 = BorderRadius.all(Radius.circular(24));
  static const r30 = BorderRadius.all(Radius.circular(30));

  static Color canvas(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
          ? const Color(0xFF131522) : const Color(0xFFF9FAFE);

  static Color mutedText(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
          ? const Color(0xFFABB2CB) : muted;

  static Color tint(BuildContext context, Color hue, {double opacity = .11}) =>
      Color.alphaBlend(hue.withValues(alpha: opacity),
          Theme.of(context).colorScheme.surface);

  static List<BoxShadow> shadow(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
          ? const []
          : [const BoxShadow(color: Color(0x0B6961A4), blurRadius: 23,
              offset: Offset(0, 9))];

  static LinearGradient gradient(BuildContext context, Color color) =>
      LinearGradient(begin: AlignmentDirectional.topStart, end: AlignmentDirectional.bottomEnd,
          colors: [tint(context, color, opacity: .16),
            tint(context, color, opacity: .055)]);

  static Color categoryColor(String category) => switch (category.toLowerCase()) {
    'logic' => const Color(0xFF785BEE),
    'memory' => const Color(0xFFEB6596),
    'math' => const Color(0xFF329FE0),
    'words' => const Color(0xFFDD9A2D),
    'focus' => const Color(0xFFE49E37),
    'speed' => const Color(0xFF3EBAB4),
    'visual' => const Color(0xFFDB699C),
    'relax' => const Color(0xFF6B9D70),
    _ => violet,
  };
}

class BrainGradientText extends StatelessWidget {
  const BrainGradientText(this.text, {super.key, this.style});
  final String text;
  final TextStyle? style;
  @override
  Widget build(BuildContext context) => ShaderMask(
    blendMode: BlendMode.srcIn,
    shaderCallback: (rect) => const LinearGradient(
      colors: [BrainStyle.violet, BrainStyle.blue],
    ).createShader(rect),
    child: Text(text, style: style ?? Theme.of(context).textTheme.headlineLarge),
  );
}

/// An icon illustration that remains sharp on any device, without downloading
/// image assets or requiring a network connection.
class BrainArtwork extends StatelessWidget {
  const BrainArtwork({super.key, required this.icon, required this.color,
    this.size = 76, this.background = true});
  final IconData icon;
  final Color color;
  final double size;
  final bool background;
  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      gradient: background ? BrainStyle.gradient(context, color) : null,
      borderRadius: BorderRadius.circular(size * .28),
    ),
    alignment: Alignment.center,
    child: Stack(alignment: Alignment.center, children: [
      Transform.translate(offset: const Offset(2, 5), child: Icon(icon,
          size: size * .53, color: color.withValues(alpha: .18))),
      Icon(icon, size: size * .52, color: color),
    ]),
  );
}
