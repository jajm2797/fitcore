import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/theme/app_tokens.dart';
import '../../../../core/widgets/fitcore_widgets.dart';
import '../bloc/auth_bloc.dart';

/// High-contrast FitCore Login Screen with unified Google Sign-In / Sign-Up CTA.
class LoginPage extends StatelessWidget {
  const LoginPage({
    super.key,
    required this.isSigningIn,
    this.errorMessage,
  });

  final bool isSigningIn;
  final String? errorMessage;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final entranceDuration = AppMotion.resolve(context, AppMotion.entrance);

    return TelemetryScaffold(
      body: LayoutBuilder(
        builder: (context, constraints) {
          final horizontalPadding =
              constraints.maxWidth >= 600 ? AppSpacing.xxl : AppSpacing.lg;

          return SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(
              horizontalPadding,
              AppSpacing.lg,
              horizontalPadding,
              AppSpacing.xl,
            ),
            child: TweenAnimationBuilder<double>(
              tween: Tween<double>(begin: 0, end: 1),
              duration: entranceDuration,
              curve: AppMotion.emphasizedCurve,
              builder: (context, progress, child) {
                return Opacity(
                  opacity: progress,
                  child: Transform.translate(
                    offset: Offset(0, (1 - progress) * 14),
                    child: child,
                  ),
                );
              },
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  const _BrandHeader(),
                  const SizedBox(height: AppSpacing.xl),
                  Text(
                    'Tu metabolismo,\nmedido con precisión.',
                    style: theme.textTheme.displayLarge,
                  ),
                  const SizedBox(height: AppSpacing.md),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 480),
                    child: Text(
                      'Calcula tu gasto energético real, ajusta tus macronutrientes diarios y registra tu progreso corporal en un solo sistema.',
                      style: theme.textTheme.bodyLarge?.copyWith(
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xl),
                  const _PhysiologyPillarsCard(),
                ],
              ),
            ),
          );
        },
      ),
      bottomBar: SafeArea(
        top: false,
        child: Container(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.lg,
            AppSpacing.md,
            AppSpacing.lg,
            AppSpacing.md,
          ),
          decoration: const BoxDecoration(
            color: AppColors.canvas,
            border: Border(top: BorderSide(color: AppColors.border)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (errorMessage != null && errorMessage!.isNotEmpty) ...[
                InlineErrorBanner(message: errorMessage!),
                const SizedBox(height: AppSpacing.sm),
              ],
              _GoogleSignInButton(
                isLoading: isSigningIn,
                onPressed: () {
                  HapticFeedback.lightImpact();
                  context
                      .read<AuthBloc>()
                      .add(const AuthGoogleSignInRequested());
                },
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                'Acceso unificado: si es tu primera vez crearemos tu perfil automáticamente.',
                style: theme.textTheme.labelMedium?.copyWith(
                  color: AppColors.textMuted,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BrandHeader extends StatelessWidget {
  const _BrandHeader();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      children: [
        Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: AppColors.accentSoft,
            borderRadius: BorderRadius.circular(AppRadii.readout),
            border: Border.all(color: AppColors.accent),
          ),
          child: const ExcludeSemantics(
            child: Icon(
              Icons.bolt_rounded,
              color: AppColors.accent,
              size: AppIconSize.md,
            ),
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        Text(
          'FitCore',
          style: theme.textTheme.headlineMedium?.copyWith(
            letterSpacing: 0.4,
          ),
        ),
      ],
    );
  }
}

class _PhysiologyPillarsCard extends StatelessWidget {
  const _PhysiologyPillarsCard();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadii.card),
        border: Border.all(color: AppColors.border),
      ),
      child: const Column(
        children: [
          _PillarRow(
            icon: Icons.monitor_weight_outlined,
            accent: AppColors.accent,
            title: 'Ecuación Mifflin-St Jeor',
            subtitle:
                'Tasa metabólica basal y gasto total calibrados a tu actividad.',
          ),
          Padding(
            padding: EdgeInsets.symmetric(vertical: AppSpacing.sm),
            child: Divider(),
          ),
          _PillarRow(
            icon: Icons.pie_chart_outline_rounded,
            accent: AppColors.secondary,
            title: 'Objetivos diarios claros',
            subtitle: 'Proteínas, carbohidratos y grasas ajustados a tu meta.',
          ),
        ],
      ),
    );
  }
}

class _PillarRow extends StatelessWidget {
  const _PillarRow({
    required this.icon,
    required this.accent,
    required this.title,
    required this.subtitle,
  });

  final IconData icon;
  final Color accent;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: AppColors.surfaceElevated,
            borderRadius: BorderRadius.circular(AppRadii.readout),
          ),
          child: ExcludeSemantics(
            child: Icon(icon, color: accent, size: AppIconSize.sm),
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: theme.textTheme.titleMedium),
              const SizedBox(height: 2),
              Text(subtitle, style: theme.textTheme.bodyMedium),
            ],
          ),
        ),
      ],
    );
  }
}

class _GoogleSignInButton extends StatelessWidget {
  const _GoogleSignInButton({
    required this.isLoading,
    required this.onPressed,
  });

  final bool isLoading;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Semantics(
      button: true,
      enabled: !isLoading,
      label: isLoading ? 'Conectando con Google' : 'Continuar con Google',
      child: SizedBox(
        width: double.infinity,
        height: AppSpacing.buttonHeight,
        child: FilledButton(
          onPressed: isLoading ? null : onPressed,
          style: FilledButton.styleFrom(
            backgroundColor: AppColors.textPrimary,
            foregroundColor: AppColors.canvas,
            disabledBackgroundColor: AppColors.surfaceElevated,
            disabledForegroundColor: AppColors.textSecondary,
          ),
          child: isLoading
              ? Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.2,
                        color: AppColors.accent,
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Text(
                      'Conectando con Google...',
                      style: theme.textTheme.labelLarge?.copyWith(
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ],
                )
              : Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const GoogleVectorMark(size: 20),
                    const SizedBox(width: AppSpacing.sm),
                    Text(
                      'Continuar con Google',
                      style: theme.textTheme.labelLarge?.copyWith(
                        color: AppColors.canvas,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
        ),
      ),
    );
  }
}
