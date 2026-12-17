import '../../domain/entities/auth_user.dart';

/// Data model for deserializing `/users/me` and `/auth/google` user payloads.
class AuthUserModel extends AuthUser {
  const AuthUserModel({
    required super.id,
    required super.email,
    required super.fullName,
    required super.authProvider,
    required super.createdAt,
    super.avatarUrl,
  });

  factory AuthUserModel.fromJson(Map<String, dynamic> json) {
    return AuthUserModel(
      id: json['id'] as String,
      email: json['email'] as String,
      fullName: json['full_name'] as String,
      avatarUrl: (json['avatar_url'] as String?) ?? (json['photo_url'] as String?),
      authProvider: (json['auth_provider'] as String?) ?? 'google',
      createdAt: DateTime.parse(json['created_at'] as String),
    );
  }
}

/// Data model for deserializing `/auth/google` and `/auth/refresh` session payloads.
class AuthSessionModel {
  const AuthSessionModel({
    required this.accessToken,
    required this.refreshToken,
    required this.user,
  });

  factory AuthSessionModel.fromJson(Map<String, dynamic> json) {
    return AuthSessionModel(
      accessToken: json['access_token'] as String,
      refreshToken: json['refresh_token'] as String,
      user: AuthUserModel.fromJson(json['user'] as Map<String, dynamic>),
    );
  }

  final String accessToken;
  final String refreshToken;
  final AuthUserModel user;
}
