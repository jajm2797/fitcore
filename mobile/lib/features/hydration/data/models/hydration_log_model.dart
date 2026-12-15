import '../../domain/entities/hydration_log.dart';

/// Data transfer model for [HydrationLog].
class HydrationLogModel {
  const HydrationLogModel({
    required this.id,
    required this.userId,
    required this.amountMl,
    required this.loggedAt,
    required this.createdAt,
  });

  final String id;
  final String userId;
  final int amountMl;
  final DateTime loggedAt;
  final DateTime createdAt;

  factory HydrationLogModel.fromJson(Map<String, dynamic> json) {
    return HydrationLogModel(
      id: json['id'] as String,
      userId: json['user_id'] as String,
      amountMl: (json['amount_ml'] as num).toInt(),
      loggedAt: DateTime.parse(json['logged_at'] as String),
      createdAt: DateTime.parse(json['created_at'] as String),
    );
  }

  HydrationLog toEntity() => HydrationLog(
        id: id,
        userId: userId,
        amountMl: amountMl,
        loggedAt: loggedAt,
        createdAt: createdAt,
      );
}
