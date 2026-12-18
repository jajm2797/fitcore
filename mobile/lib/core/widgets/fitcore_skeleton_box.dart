import 'package:flutter/material.dart';

import '../theme/app_tokens.dart';

/// Animated skeleton placeholder box respecting OS `reduce motion` preferences.
class FitCoreSkeletonBox extends StatefulWidget {
  const FitCoreSkeletonBox({
    super.key,
    this.width = double.infinity,
    required this.height,
    this.borderRadius = AppRadii.readout,
  });

  final double width;
  final double height;
  final double borderRadius;

  @override
  State<FitCoreSkeletonBox> createState() => _FitCoreSkeletonBoxState();
}

class _FitCoreSkeletonBoxState extends State<FitCoreSkeletonBox>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  bool _started = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (reduceMotion) {
      _controller.stop();
      _controller.value = 0.0;
    } else if (!_started) {
      _started = true;
      _controller.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final color = Color.lerp(
          palette.surfaceMuted,
          palette.surfaceElevated,
          _controller.value,
        );
        return Container(
          width: widget.width,
          height: widget.height,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(widget.borderRadius),
            border: Border.all(
              color: palette.border.withValues(alpha: 0.45),
            ),
          ),
        );
      },
    );
  }
}
