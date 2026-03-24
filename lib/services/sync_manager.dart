import 'dart:async';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:offline_sync_queue/models/sync_queue.dart';
import 'package:offline_sync_queue/services/local_storage_service.dart';
import 'package:offline_sync_queue/services/remote_sync_service.dart';

class SyncManager {
  final LocalStorageService _localStorage = LocalStorageService();
  final RemoteSyncService _remoteSync = RemoteSyncService();
  final Connectivity _connectivity = Connectivity();

  final _syncController = StreamController<SyncStatus>.broadcast();
  Stream<SyncStatus> get syncStatusStream => _syncController.stream;

  bool _isSyncing = false;
  Timer? _retryTimer;

  void startPeriodicSync() {
    Timer.periodic(const Duration(minutes: 5), (timer) {
      print('⏰ Periodic sync check...');
      checkAndSync();
    });
  }

  // Call it in startListening
  void startListening() {
    _connectivity.onConnectivityChanged.listen((result) {
      if (result != ConnectivityResult.none) {
        processSyncQueue();
      }
    });

    // Also check periodically
    startPeriodicSync();
  }

  Future<void> processSyncQueue() async {
    if (_isSyncing) {
      print('⚠️ Already syncing');
      return;
    }

    final connectivityResult = await _connectivity.checkConnectivity();
    if (connectivityResult == ConnectivityResult.none) {
      print('📴 No internet');
      _syncController.add(SyncStatus.failed);
      return;
    }

    _isSyncing = true;
    _syncController.add(SyncStatus.processing);

    try {
      final pendingOps = _localStorage.getPendingOperations();
      print('🔄 Processing ${pendingOps.length} operations');

      if (pendingOps.isEmpty) {
        print('✅ No pending operations');
        _syncController.add(SyncStatus.completed);
        _isSyncing = false; // IMPORTANT: Reset here
        return;
      }

      for (var op in pendingOps) {
        print('\n--- Processing ${op.operationType} ---');

        try {
          final success = await _remoteSync.syncOperation(op);

          if (success) {
            await _localStorage.removeFromQueue(op.id);
            print('✅ Removed from queue');
          } else {
            print('❌ Failed');
          }
        } catch (e) {
          print('🔥 Error: $e');
        }

        await Future.delayed(const Duration(milliseconds: 500));
      }
    } catch (e) {
      print('🔥 Sync error: $e');
    } finally {
      _isSyncing = false; // ALWAYS reset this
      _syncController.add(SyncStatus.completed);
      print('✅ Sync completed');
    }
  }

  Future<void> checkAndSync() async {
    if (_isSyncing) {
      print('⚠️ Already syncing, not triggering new sync');
      return;
    }

    print('🔍 Checking connectivity for sync...');
    final connectivityResult = await _connectivity.checkConnectivity();

    if (connectivityResult != ConnectivityResult.none) {
      print('📶 Internet connected - starting sync');
      processSyncQueue();
    } else {
      print('📴 No internet - waiting for connection');
    }
  }

  Future<void> queueOperation({
    required String operationType,
    required String entityType,
    required String entityId,
    required Map<String, dynamic> data,
  }) async {
    final operation = SyncOperation(
      operationType: operationType,
      entityType: entityType,
      entityId: entityId,
      data: data,
    );

    await _localStorage.addToQueue(operation);
    final queueSize = _localStorage.getPendingOperations().length;
    print('📥 Operation queued: $operationType - Queue size: $queueSize');

    // Verify it was added
    final op = _localStorage.syncQueueBox.get(operation.id);
    print('✅ Operation verified in queue: ${op != null}');

    // Only trigger sync if not already syncing
    if (!_isSyncing) {
      await checkAndSync();
    } else {
      print(
        '⚠️ Sync already in progress, new operation will be processed later',
      );
    }
  }

  void dispose() {
    _retryTimer?.cancel();
    _syncController.close();
  }
}
