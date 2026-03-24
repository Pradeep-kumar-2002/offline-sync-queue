import 'package:hive/hive.dart';
import 'package:uuid/uuid.dart';

part 'sync_queue.g.dart';

@HiveType(typeId: 1)
class SyncOperation {
  @HiveField(0)
  final String id;
  
  @HiveField(1)
  final String operationType;
  
  @HiveField(2)
  final String entityType;
  
  @HiveField(3)
  final String entityId;
  
  @HiveField(4)
  final Map<String, dynamic> data;
  
  @HiveField(5)
  final DateTime timestamp;
  
  @HiveField(6)
  int retryCount;
  
  @HiveField(7)
  DateTime? lastRetryTime;
  
  @HiveField(8)
  SyncStatus status;
  
  SyncOperation({
    String? id,
    required this.operationType,
    required this.entityType,
    required this.entityId,
    required this.data,
    DateTime? timestamp,
    this.retryCount = 0,
    this.lastRetryTime,
    this.status = SyncStatus.pending,
  })  : id = id ?? const Uuid().v4(),
        timestamp = timestamp ?? DateTime.now();
  
  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'operationType': operationType,
      'entityType': entityType,
      'entityId': entityId,
      'data': data,
      'timestamp': timestamp.toIso8601String(),
    };
  }
}

@HiveType(typeId: 2)
enum SyncStatus {
  @HiveField(0)
  pending,
  
  @HiveField(1)
  processing,
  
  @HiveField(2)
  completed,
  
  @HiveField(3)
  failed,
}