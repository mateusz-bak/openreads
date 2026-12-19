import 'dart:math';

import 'package:flutter/material.dart';
import 'package:openreads/core/themes/app_motion.dart';

void launchSparkBurst(BuildContext context, {bool small = false}) {
  if (context.reduceMotion) return;

  final box = context.findRenderObject();
  if (box is! RenderBox || !box.hasSize) return;

  final overlay = Overlay.of(context, rootOverlay: true);
  final colorScheme = Theme.of(context).colorScheme;
  final origin = box.localToGlobal(
    box.size.center(Offset.zero),
    ancestor: overlay.context.findRenderObject(),
  );

  // in the overlay, so cards and sheets don't cut the sparks
  late final OverlayEntry entry;
  entry = OverlayEntry(
    builder: (_) => SparkBurst(
      origin: origin,
      small: small,
      colors: [
        colorScheme.primary,
        colorScheme.secondary,
        colorScheme.tertiary,
        colorScheme.primaryContainer,
      ],
      onCompleted: () {
        entry.remove();
        entry.dispose();
      },
    ),
  );

  overlay.insert(entry);
}

class SparkBurst extends StatefulWidget {
  const SparkBurst({
    super.key,
    required this.origin,
    required this.colors,
    required this.onCompleted,
    this.small = false,
  });

  final Offset origin;
  final bool small;
  final List<Color> colors;
  final VoidCallback onCompleted;

  @override
  State<SparkBurst> createState() => _SparkBurstState();
}

class _SparkBurstState extends State<SparkBurst>
    with SingleTickerProviderStateMixin {
  late final List<double> _distances;
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();

    final random = Random();
    _distances = List.generate(
      widget.small ? 8 : 18,
      (_) => widget.small
          ? 22 + random.nextDouble() * 10
          : 80 + random.nextDouble() * 60,
    );

    _controller = AnimationController(
      vsync: this,
      duration: widget.small ? AppMotion.long : Durations.extralong1,
    );
    _controller.forward().whenComplete(widget.onCompleted);
  }

  @override
  void dispose() {
    _controller.dispose();

    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: CustomPaint(
        size: Size.infinite,
        painter: _SparkBurstPainter(
          animation: _controller,
          origin: widget.origin,
          colors: widget.colors,
          distances: _distances,
          sparkRadius: widget.small ? 2.5 : 5,
        ),
      ),
    );
  }
}

class _SparkBurstPainter extends CustomPainter {
  _SparkBurstPainter({
    required this.animation,
    required this.origin,
    required this.colors,
    required this.distances,
    required this.sparkRadius,
  }) : super(repaint: animation);

  final Animation<double> animation;
  final Offset origin;
  final List<Color> colors;
  final List<double> distances;
  final double sparkRadius;

  @override
  void paint(Canvas canvas, Size size) {
    final progress = AppMotion.enter.transform(animation.value);
    // faded in, so slow first frames don't show the sparks bunched up
    final fadeIn = min(1.0, animation.value / 0.15);
    final alpha = (255 * fadeIn * (1 - animation.value)).round();
    final paint = Paint();

    for (var i = 0; i < distances.length; i++) {
      final angle = 2 * pi * i / distances.length;

      paint.color = colors[i % colors.length].withAlpha(alpha);

      canvas.drawCircle(
        origin + Offset.fromDirection(angle, distances[i] * progress),
        sparkRadius * (1 - 0.7 * progress),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_SparkBurstPainter oldDelegate) => false;
}
