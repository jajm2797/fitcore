import 'package:equatable/equatable.dart';

/// Domain entity representing a single water intake log entry.
class HydrationLog extends Equatable {
  const HydrationLog({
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

  @override
  List<Object?> get props => [id, userId, amountMl, loggedAt, createdAt];
}
