import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../app/theme.dart';

class AuraButton extends StatefulWidget {
  const AuraButton({super.key, required this.onTap, this.size = 240, required this.label});
  final VoidCallback onTap;
  final double size;
  final String label;
  @override State<AuraButton> createState() => _AuraButtonState();
}
class _AuraButtonState extends State<AuraButton> with SingleTickerProviderStateMixin {
  late final AnimationController animation = AnimationController(vsync: this, duration: const Duration(seconds: 4))..repeat(reverse: true);
  @override void dispose() { animation.dispose(); super.dispose(); }
  @override Widget build(BuildContext context) {
    final reduce = MediaQuery.disableAnimationsOf(context);
    return RepaintBoundary(child: SizedBox(width: widget.size, height: widget.size,
      child: AnimatedBuilder(animation: animation, builder: (_, __) {
        final pulse = reduce ? .5 : animation.value;
        return Stack(alignment: Alignment.center, children: [
          Container(decoration: BoxDecoration(shape: BoxShape.circle, gradient: RadialGradient(colors: [Palette.emerald.withValues(alpha: .34 + pulse * .1), Palette.sage.withValues(alpha: .17), Colors.transparent], stops: const [.2, .63, 1]))),
          for (final inset in [14.0, 32.0, 50.0]) Positioned.fill(left: inset, right: inset, top: inset, bottom: inset,
            child: Transform.scale(scale: 0.98 + pulse * .04, child: DecoratedBox(decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: Palette.sage.withValues(alpha: .25 + pulse * .28)))))),
          for (var i = 0; i < 6; i++) Transform.translate(offset: Offset(math.cos(i * math.pi / 3 + (reduce ? 0 : pulse * .2)) * widget.size * .39, math.sin(i * math.pi / 3 + (reduce ? 0 : pulse * .2)) * widget.size * .39), child: Container(width: 3, height: 3, decoration: const BoxDecoration(color: Palette.sage, shape: BoxShape.circle))),
          Semantics(label: widget.label, button: true, child: SizedBox(width: 100, height: 100, child: Material(color: Palette.green, elevation: 14, shadowColor: Palette.emerald, shape: const CircleBorder(), child: InkWell(customBorder: const CircleBorder(), onTap: widget.onTap, child: const Icon(Icons.power_settings_new_rounded, color: Colors.white, size: 49))))),
        ]);
      }),
    ));
  }
}
