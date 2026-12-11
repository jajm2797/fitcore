import 'package:equatable/equatable.dart';

/// Pure domain entity representing an authenticated FitCore user.
class AuthUser extends Equatable {
  const AuthUser({
    required this.id,
    required this.email,
    required this.fullName,
    required this.authProvider,
    required this.createdAt,
    this.avatarUrl,
  });

  final String id;
  final String email;
  final String fullName;
  final String? avatarUrl;
  final String authProvider;
  final DateTime createdAt;

  @override
  List<Object?> get props => [
        id,
        email,
        fullName,
        avatarUrl,
        authProvider,
        createdAt,
      ];
}
