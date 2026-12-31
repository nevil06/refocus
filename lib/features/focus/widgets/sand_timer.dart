import 'package:flutter/material.dart';
import '../../../app/theme.dart';

/// The session as an hourglass: sand rises behind the clock as time passes. Digits are light above
/// the sand and dark where it covers them, so they stay readable at any level.
class SandTimer extends StatelessWidget {
  final double progress;
  final String time;
  final Widget Function(BuildContext context, Color ink, Color muted) details;

  /// Moves the clock down to leave room for a notice above it.
  final bool hasNotice;

  const SandTimer({super.key, required this.progress, required this.time, required this.details, this.hasNotice = false});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final level = progress.clamp(0.0, 1.0);
    return Stack(
      fit: StackFit.expand,
      children: [
        ColoredBox(color: c.background),
        _face(context, c.sand, c.ink, c.muted),
        ClipPath(
          clipper: SandClipper(level),
          child: ColoredBox(
            color: c.sand,
            child: ExcludeSemantics(child: _face(context, c.onSand, c.onSand, c.onSand)),
          ),
        ),
      ],
    );
  }

  Widget _face(BuildContext context, Color digits, Color ink, Color muted) => Align(
        alignment: Alignment(0, hasNotice ? 0.25 : 0),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              FittedBox(child: _Digits(time: time, color: digits)),
              const SizedBox(height: 16),
              details(context, ink, muted),
            ],
          ),
        ),
      );
}

/// Equal-width digits, so the clock doesn't shift every second.
class _Digits extends StatelessWidget {
  final String time;
  final Color color;
  const _Digits({required this.time, required this.color});

  @override
  Widget build(BuildContext context) {
    final style = context.text.displayLarge!.copyWith(fontSize: 92, color: color);
    return Semantics(
      label: '$time left',
      excludeSemantics: true,
      child: MediaQuery.withNoTextScaling(
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final ch in time.split(''))
              SizedBox(width: ch == ':' ? 28 : 58, child: Center(child: Text(ch, style: style, softWrap: false))),
          ],
        ),
      ),
    );
  }
}

class SandClipper extends CustomClipper<Path> {
  final double level;
  const SandClipper(this.level);

  @override
  Path getClip(Size size) {
    if (level <= 0) return Path();
    if (level >= 1) return Path()..addRect(Offset.zero & size);
    // A low heap in the middle, like sand that has just landed. It flattens at both ends.
    final heap = 44.0 * (1 - (2 * level - 1).abs()).clamp(0.15, 1.0);
    final top = size.height * (1 - level);
    return Path()
      ..moveTo(0, top + heap * 0.6)
      ..cubicTo(size.width * 0.28, top + heap * 0.5, size.width * 0.36, top - heap * 0.5, size.width * 0.5,
          top - heap * 0.5)
      ..cubicTo(size.width * 0.64, top - heap * 0.5, size.width * 0.72, top + heap * 0.5, size.width,
          top + heap * 0.6)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
  }

  @override
  bool shouldReclip(SandClipper old) => old.level != level;
}
