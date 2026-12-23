import 'dart:math';

import 'package:flutter/material.dart';

import 'content.dart';
import 'progress.dart';

abstract final class LearnColors {
  static const ink = Color(0xFF2B2D42);
  static const softInk = Color(0xFF5C5F7A);
  static const sky = Color(0xFFDFF3FF);
  static const go = Color(0xFF2FA84F);
  static const goDark = Color(0xFF1F7F39);
  static const star = Color(0xFFFFC93C);
}

ThemeData learnTheme() => ThemeData(
  fontFamily: 'Fredoka',
  scaffoldBackgroundColor: LearnColors.sky,
  colorScheme: ColorScheme.fromSeed(seedColor: LearnColors.go),
  textTheme: const TextTheme().apply(bodyColor: LearnColors.ink, displayColor: LearnColors.ink),
);

Color darker(Color c) => Color.lerp(c, Colors.black, 0.25)!;

/// Keeps every screen comfortable on small phones and on tablets.
class LearnPage extends StatelessWidget {
  const LearnPage({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 620),
          child: LayoutBuilder(
            builder: (_, box) {
              // Very short phones get the same layout, drawn a little smaller.
              final zoom = max(1.0, 680 / box.maxHeight);
              return FittedBox(
                child: SizedBox(width: box.maxWidth * zoom, height: box.maxHeight * zoom, child: child),
              );
            },
          ),
        ),
      ),
    ),
  );
}

/// A chunky button that sinks when pressed.
class BigButton extends StatefulWidget {
  const BigButton({
    super.key,
    required this.child,
    required this.onTap,
    this.color = LearnColors.go,
    this.edge,
    this.padding = const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
    this.radius = 28,
    this.semanticLabel,
  });

  final Widget child;
  final VoidCallback? onTap;
  final Color color;
  final Color? edge;
  final EdgeInsets padding;
  final double radius;
  final String? semanticLabel;

  @override
  State<BigButton> createState() => _BigButtonState();
}

class _BigButtonState extends State<BigButton> {
  bool _down = false;

  void _press(bool down) {
    if (widget.onTap != null && _down != down) setState(() => _down = down);
  }

  @override
  Widget build(BuildContext context) {
    const depth = 6.0;
    return Semantics(
      button: true,
      enabled: widget.onTap != null,
      label: widget.semanticLabel,
      excludeSemantics: widget.semanticLabel != null,
      onTap: widget.onTap,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        onTapDown: (_) => _press(true),
        onTapUp: (_) => _press(false),
        onTapCancel: () => _press(false),
        child: Padding(
          padding: EdgeInsets.only(top: _down ? depth : 0, bottom: _down ? 0 : depth),
          child: Container(
            padding: widget.padding,
            decoration: BoxDecoration(
              color: widget.color,
              borderRadius: BorderRadius.circular(widget.radius),
              boxShadow: [
                BoxShadow(color: widget.edge ?? darker(widget.color), offset: Offset(0, _down ? 0 : depth)),
              ],
            ),
            child: widget.child,
          ),
        ),
      ),
    );
  }
}

class Picture extends StatelessWidget {
  const Picture(this.asset, {super.key, this.size});
  final String asset;
  final double? size;

  @override
  Widget build(BuildContext context) =>
      Image.asset(asset, width: size, height: size, fit: BoxFit.contain, excludeFromSemantics: true);
}

/// Pip, or the person [who], with a speech bubble. Tapping says the line again.
class PipSays extends StatelessWidget {
  const PipSays(this.text, {super.key, required this.onTap, this.size = 76, this.who});
  final String text;
  final VoidCallback onTap;
  final double size;
  final String? who;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: '$text Tap to hear it again.',
    excludeSemantics: true,
    onTap: onTap,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Row(
        children: [
          Picture(pictureAsset(who ?? 'parrot'), size: size),
          const SizedBox(width: 8),
          Expanded(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(22)),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      text,
                      style: const TextStyle(fontSize: 24, height: 1.15, fontWeight: FontWeight.w600),
                    ),
                  ),
                  const SizedBox(width: 8),
                  const Icon(Icons.volume_up_rounded, size: 34, color: LearnColors.go),
                ],
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

/// Shakes its child each time [count] goes up.
class Shake extends StatelessWidget {
  const Shake({super.key, required this.count, required this.child});
  final int count;
  final Widget child;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    key: ValueKey(count),
    tween: Tween(begin: count == 0 ? 1 : 0, end: 1),
    duration: const Duration(milliseconds: 400),
    builder: (_, t, child) =>
        Transform.translate(offset: Offset(sin(t * pi * 6) * 9 * (1 - t), 0), child: child),
    child: child,
  );
}

/// Gently grows and shrinks while [on], to show where to tap.
class Pulse extends StatefulWidget {
  const Pulse({super.key, this.on = true, required this.child});
  final bool on;
  final Widget child;

  @override
  State<Pulse> createState() => _PulseState();
}

class _PulseState extends State<Pulse> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 650));

  void _sync() {
    final run = widget.on && !MediaQuery.disableAnimationsOf(context);
    if (run && !_c.isAnimating) _c.repeat(reverse: true);
    if (!run) {
      _c.stop();
      _c.value = 0;
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(Pulse old) {
    super.didUpdateWidget(old);
    _sync();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      ScaleTransition(scale: Tween(begin: 1.0, end: 1.05).animate(_c), child: widget.child);
}

/// A tappable answer: white, green once right, faded once tried.
class ChoiceCard extends StatelessWidget {
  const ChoiceCard({
    super.key,
    required this.label,
    this.pictureAsset,
    required this.right,
    required this.tried,
    this.active = false,
    this.fontSize = 36,
    required this.onTap,
  });

  final String label;

  /// Shown instead of the label.
  final String? pictureAsset;
  final bool right;
  final bool tried;

  /// Being read out loud.
  final bool active;
  final double fontSize;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Shake(
    count: tried ? 1 : 0,
    child: AnimatedOpacity(
      duration: const Duration(milliseconds: 300),
      opacity: tried ? 0.3 : 1,
      child: BigButton(
        onTap: tried ? null : onTap,
        semanticLabel: label,
        color: right
            ? const Color(0xFFB9F2C5)
            : active
            ? const Color(0xFFFFE9A8)
            : Colors.white,
        edge: right ? LearnColors.go : const Color(0xFFB9D7EA),
        padding: const EdgeInsets.all(12),
        child: Center(
          child: pictureAsset != null
              ? Picture(pictureAsset!, size: double.infinity)
              : FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    label,
                    style: TextStyle(fontSize: fontSize, fontWeight: FontWeight.w600, height: 1.1),
                  ),
                ),
        ),
      ),
    ),
  );
}

/// One star for each part of today's plan, filled in once it is done.
class DayStars extends StatelessWidget {
  const DayStars(this.day, {super.key, this.size = 34, this.emptyColor = const Color(0xFFB4BDCB)});
  final DayPlan day;
  final double size;
  final Color emptyColor;

  @override
  Widget build(BuildContext context) => Semantics(
    label: '${day.done.length} of ${day.parts.length} done today',
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final part in day.parts)
          Icon(
            day.done.contains(part) ? Icons.star_rounded : Icons.star_outline_rounded,
            size: size,
            color: day.done.contains(part) ? LearnColors.star : emptyColor,
          ),
      ],
    ),
  );
}
