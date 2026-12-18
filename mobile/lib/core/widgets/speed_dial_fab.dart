import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/app_tokens.dart';

/// Single action item inside [SpeedDialFab].
@immutable
class SpeedDialAction {
  const SpeedDialAction({
    required this.key,
    required this.label,
    required this.icon,
    required this.onTap,
    this.accentColor,
  });

  final Key key;
  final String label;
  final IconData icon;
  final VoidCallback onTap;
  final Color? accentColor;
}

/// Expandable global quick-action Speed Dial FAB (`CU-31`).
class SpeedDialFab extends StatefulWidget {
  const SpeedDialFab({
    super.key,
    required this.actions,
  });

  final List<SpeedDialAction> actions;

  @override
  State<SpeedDialFab> createState() => _SpeedDialFabState();
}

class _SpeedDialFabState extends State<SpeedDialFab>
    with SingleTickerProviderStateMixin {
  bool _isOpen = false;

  void _toggle() {
    HapticFeedback.lightImpact();
    setState(() => _isOpen = !_isOpen);
  }

  void _closeAndRun(VoidCallback action) {
    HapticFeedback.selectionClick();
    setState(() => _isOpen = false);
    action();
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final theme = Theme.of(context);
    final duration = AppMotion.resolve(context, AppMotion.fast);

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        if (_isOpen)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.sm),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (var i = 0; i < widget.actions.length; i++) ...[
                  _SpeedDialActionChip(
                    action: widget.actions[i],
                    onPressed: () => _closeAndRun(widget.actions[i].onTap),
                  ),
                  if (i < widget.actions.length - 1)
                    const SizedBox(height: AppSpacing.xs),
                ],
              ],
            ),
          ),
        Semantics(
          button: true,
          label: _isOpen
              ? 'Cerrar acciones rápidas'
              : 'Abrir acciones rápidas',
          child: FloatingActionButton(
            key: const ValueKey<String>('global_speed_dial_fab'),
            heroTag: 'global_speed_dial_fab',
            onPressed: _toggle,
            backgroundColor: palette.accent,
            foregroundColor: palette.onAccent,
            elevation: 4,
            tooltip: _isOpen ? 'Cerrar menú rápido' : 'Acciones rápidas',
            child: AnimatedRotation(
              turns: _isOpen ? 0.125 : 0.0,
              duration: duration,
              curve: AppMotion.standardCurve,
              child: Icon(
                _isOpen ? Icons.close_rounded : Icons.add_rounded,
                size: AppIconSize.lg,
              ),
            ),
          ),
        ),
        if (_isOpen)
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.xxs),
            child: Text(
              'Acción rápida',
              style: theme.textTheme.labelSmall?.copyWith(
                color: palette.textMuted,
              ),
            ),
          ),
      ],
    );
  }
}

class _SpeedDialActionChip extends StatelessWidget {
  const _SpeedDialActionChip({
    required this.action,
    required this.onPressed,
  });

  final SpeedDialAction action;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final theme = Theme.of(context);
    final badgeColor = action.accentColor ?? palette.accent;

    return Material(
      color: palette.surfaceElevated,
      elevation: 4,
      borderRadius: BorderRadius.circular(AppRadii.pill),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        key: action.key,
        onTap: onPressed,
        child: Container(
          constraints: const BoxConstraints(
            minHeight: AppSpacing.minTouchTarget,
          ),
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md,
            vertical: AppSpacing.xs,
          ),
          decoration: BoxDecoration(
            border: Border.all(color: palette.border),
            borderRadius: BorderRadius.circular(AppRadii.pill),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                action.label,
                style: theme.textTheme.labelLarge?.copyWith(
                  color: palette.textPrimary,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: badgeColor.withValues(alpha: 0.16),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  action.icon,
                  size: AppIconSize.sm,
                  color: badgeColor,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
