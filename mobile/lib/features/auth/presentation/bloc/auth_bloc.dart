import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/error/failures.dart';
import '../../../anthropometry/domain/entities/biometrics_entities.dart';
import '../../../anthropometry/domain/usecases/anthropometry_usecases.dart';
import '../../domain/entities/auth_user.dart';
import '../../domain/usecases/auth_usecases.dart';

/// Events processed by [AuthBloc].
sealed class AuthEvent extends Equatable {
  const AuthEvent();

  @override
  List<Object?> get props => const [];
}

/// Checks stored tokens on startup or after an error retry.
final class AuthSessionChecked extends AuthEvent {
  const AuthSessionChecked();
}

/// Starts the Google Sign-In + FitCore JWT exchange flow.
final class AuthGoogleSignInRequested extends AuthEvent {
  const AuthGoogleSignInRequested();
}

/// Transitions an authenticated user from onboarding to the metabolic summary screen.
final class AuthOnboardingCompleted extends AuthEvent {
  const AuthOnboardingCompleted(this.summary);

  final BiometricSummary summary;

  @override
  List<Object?> get props => [summary];
}

/// Reloads the live metabolic summary for an already authenticated user.
final class AuthSummaryRefreshRequested extends AuthEvent {
  const AuthSummaryRefreshRequested();
}

/// Signs the user out and clears local tokens.
final class AuthSignOutRequested extends AuthEvent {
  const AuthSignOutRequested();
}

/// Triggered by [AuthInterceptor] when background token refresh fails irrevocably.
final class AuthSessionExpired extends AuthEvent {
  const AuthSessionExpired();
}

/// States emitted by [AuthBloc] driving top-level session routing.
sealed class AuthState extends Equatable {
  const AuthState();

  @override
  List<Object?> get props => const [];
}

/// Initial splash state while checking secure storage and session validity.
final class AuthCheckingSession extends AuthState {
  const AuthCheckingSession();
}

/// Unauthenticated state displaying the Login Screen.
final class AuthUnauthenticated extends AuthState {
  const AuthUnauthenticated({this.errorMessage});

  final String? errorMessage;

  @override
  List<Object?> get props => [errorMessage];
}

/// Interactive Google Sign-In in progress.
final class AuthSigningIn extends AuthState {
  const AuthSigningIn();
}

/// User is authenticated via JWT, but `/biometrics/summary` returned 404.
final class AuthNeedsOnboarding extends AuthState {
  const AuthNeedsOnboarding({required this.user});

  final AuthUser user;

  @override
  List<Object?> get props => [user];
}

/// User is authenticated and has a complete biometric & metabolic profile.
final class AuthAuthenticated extends AuthState {
  const AuthAuthenticated({
    required this.user,
    required this.summary,
    this.isRefreshing = false,
  });

  final AuthUser user;
  final BiometricSummary summary;
  final bool isRefreshing;

  @override
  List<Object?> get props => [user, summary, isRefreshing];
}

/// Recoverable error while loading `/biometrics/summary` after authentication.
final class AuthSummaryError extends AuthState {
  const AuthSummaryError({
    required this.user,
    required this.message,
  });

  final AuthUser user;
  final String message;

  @override
  List<Object?> get props => [user, message];
}

/// Manages session restoration, Google Sign-In, logout, and post-login onboarding routing.
class AuthBloc extends Bloc<AuthEvent, AuthState> {
  AuthBloc({
    required RestoreSessionUseCase restoreSession,
    required SignInWithGoogleUseCase signInWithGoogle,
    required SignOutUseCase signOut,
    required GetBiometricSummaryUseCase getBiometricSummary,
  })  : _restoreSession = restoreSession,
        _signInWithGoogle = signInWithGoogle,
        _signOut = signOut,
        _getBiometricSummary = getBiometricSummary,
        super(const AuthCheckingSession()) {
    on<AuthSessionChecked>(_onSessionChecked);
    on<AuthGoogleSignInRequested>(_onGoogleSignInRequested);
    on<AuthOnboardingCompleted>(_onOnboardingCompleted);
    on<AuthSummaryRefreshRequested>(_onSummaryRefreshRequested);
    on<AuthSignOutRequested>(_onSignOutRequested);
    on<AuthSessionExpired>(_onSessionExpired);
  }

  final RestoreSessionUseCase _restoreSession;
  final SignInWithGoogleUseCase _signInWithGoogle;
  final SignOutUseCase _signOut;
  final GetBiometricSummaryUseCase _getBiometricSummary;

  Future<void> _onSessionChecked(
    AuthSessionChecked event,
    Emitter<AuthState> emit,
  ) async {
    emit(const AuthCheckingSession());
    final result = await _restoreSession();
    await result.fold(
      (failure) async {
        emit(AuthUnauthenticated(errorMessage: failure.message));
      },
      (user) async {
        if (user == null) {
          emit(const AuthUnauthenticated());
          return;
        }
        await _resolveOnboardingRoute(user, emit);
      },
    );
  }

  Future<void> _onGoogleSignInRequested(
    AuthGoogleSignInRequested event,
    Emitter<AuthState> emit,
  ) async {
    emit(const AuthSigningIn());
    final result = await _signInWithGoogle();
    await result.fold(
      (failure) async {
        if (failure is CancelledFailure) {
          emit(const AuthUnauthenticated());
        } else {
          emit(AuthUnauthenticated(errorMessage: failure.message));
        }
      },
      (user) async {
        await _resolveOnboardingRoute(user, emit);
      },
    );
  }

  Future<void> _resolveOnboardingRoute(
    AuthUser user,
    Emitter<AuthState> emit,
  ) async {
    final summaryResult = await _getBiometricSummary();
    summaryResult.fold(
      (failure) {
        if (failure is NotFoundFailure) {
          emit(AuthNeedsOnboarding(user: user));
        } else if (failure is UnauthorizedFailure) {
          emit(AuthUnauthenticated(errorMessage: failure.message));
        } else {
          emit(AuthSummaryError(user: user, message: failure.message));
        }
      },
      (summary) {
        emit(AuthAuthenticated(user: user, summary: summary));
      },
    );
  }

  void _onOnboardingCompleted(
    AuthOnboardingCompleted event,
    Emitter<AuthState> emit,
  ) {
    final current = state;
    final AuthUser? user = switch (current) {
      AuthNeedsOnboarding(:final user) => user,
      AuthAuthenticated(:final user) => user,
      AuthSummaryError(:final user) => user,
      _ => null,
    };
    if (user != null) {
      emit(AuthAuthenticated(user: user, summary: event.summary));
    }
  }

  Future<void> _onSummaryRefreshRequested(
    AuthSummaryRefreshRequested event,
    Emitter<AuthState> emit,
  ) async {
    final current = state;
    final AuthUser? user = switch (current) {
      AuthAuthenticated(:final user) => user,
      AuthSummaryError(:final user) => user,
      _ => null,
    };
    if (user == null) return;

    if (current is AuthAuthenticated) {
      emit(
        AuthAuthenticated(
          user: current.user,
          summary: current.summary,
          isRefreshing: true,
        ),
      );
    } else {
      emit(const AuthCheckingSession());
    }
    await _resolveOnboardingRoute(user, emit);
  }

  Future<void> _onSignOutRequested(
    AuthSignOutRequested event,
    Emitter<AuthState> emit,
  ) async {
    await _signOut();
    emit(const AuthUnauthenticated());
  }

  void _onSessionExpired(
    AuthSessionExpired event,
    Emitter<AuthState> emit,
  ) {
    emit(
      const AuthUnauthenticated(
        errorMessage: 'Tu sesión expiró. Vuelve a iniciar sesión.',
      ),
    );
  }
}
