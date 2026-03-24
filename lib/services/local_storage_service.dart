import 'package:hive_flutter/hive_flutter.dart';
import 'package:offline_sync_queue/models/note.dart';
import 'package:offline_sync_queue/models/sync_queue.dart';

class LocalStorageService {
  static const String _notesBox = 'notes_box';  // Make private
  static const String _syncQueueBox = 'sync_queue_box';  // Make private
  
  static final LocalStorageService _instance = LocalStorageService._internal();
  
  factory LocalStorageService() {
    return _instance;
  }
  
  LocalStorageService._internal();
  
  static Future<void> init() async {
    await Hive.initFlutter();
    
    // Register adapters
    Hive.registerAdapter(NoteAdapter());
    Hive.registerAdapter(SyncOperationAdapter());
    Hive.registerAdapter(SyncStatusAdapter());
    
    // Open boxes
    await Hive.openBox<Note>(_notesBox);
    await Hive.openBox<SyncOperation>(_syncQueueBox);
  }
  
  Box<Note> get notesBox => Hive.box<Note>(_notesBox);
  Box<SyncOperation> get syncQueueBox => Hive.box<SyncOperation>(_syncQueueBox);
  
  // Notes operations
  Future<void> saveNote(Note note) async {
    await notesBox.put(note.id, note);
  }
  
  List<Note> getAllNotes() {
    final notes = notesBox.values.toList();
    notes.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    return notes;
  }
  
  Note? getNote(String id) => notesBox.get(id);
  
  // Sync queue operations
  Future<void> addToQueue(SyncOperation operation) async {
    await syncQueueBox.put(operation.id, operation);
  }
  
  List<SyncOperation> getPendingOperations() {
    final operations = syncQueueBox.values
        .where((op) => op.status == SyncStatus.pending)
        .toList();
    operations.sort((a, b) => a.timestamp.compareTo(b.timestamp));
    return operations;
  }
  
  Future<void> updateOperationStatus(String id, SyncStatus status) async {
    final op = syncQueueBox.get(id);
    if (op != null) {
      final updatedOp = SyncOperation(
        id: op.id,
        operationType: op.operationType,
        entityType: op.entityType,
        entityId: op.entityId,
        data: op.data,
        timestamp: op.timestamp,
        retryCount: op.retryCount,
        lastRetryTime: op.lastRetryTime,
        status: status,
      );
      await syncQueueBox.put(id, updatedOp);
    }
  }
  
  Future<void> removeFromQueue(String id) async {
    await syncQueueBox.delete(id);
  }
}