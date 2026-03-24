import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:offline_sync_queue/models/note.dart';
import 'package:offline_sync_queue/models/sync_queue.dart';
import 'package:offline_sync_queue/services/local_storage_service.dart';
import 'package:offline_sync_queue/services/sync_manager.dart';
import 'package:uuid/uuid.dart';

// Simple providers without code generation
final syncManagerProvider = Provider<SyncManager>((ref) {
  final manager = SyncManager();
  ref.onDispose(() => manager.dispose());
  return manager;
});

final syncStatusProvider = StreamProvider<SyncStatus>((ref) {
  final manager = ref.watch(syncManagerProvider);
  return manager.syncStatusStream;
});

// Note list provider
final noteListProvider = Provider<List<Note>>((ref) {
  return LocalStorageService().getAllNotes();
});

// Note list notifier for state management
class NoteListNotifier extends StateNotifier<List<Note>> {
  final LocalStorageService _localStorage = LocalStorageService();
  final SyncManager _syncManager;
  StreamSubscription? _syncSubscription;

  NoteListNotifier(this._syncManager) : super([]) {
    loadNotes();

    // Auto-fix unsynced notes when app starts
    _fixUnsyncedNotes();

    _syncSubscription = _syncManager.syncStatusStream.listen((status) {
      print('📡 Sync status received: $status');
      if (status == SyncStatus.completed) {
        print('🔄 Sync completed - reloading notes');
        loadNotes();
      }
    });
  }

  Future<void> _fixUnsyncedNotes() async {
    print('\n🔧 AUTO-FIXING UNSYNCED NOTES ON STARTUP');

    final allNotes = _localStorage.getAllNotes();
    final unsyncedNotes = allNotes.where((note) => !note.isSynced).toList();

    if (unsyncedNotes.isEmpty) {
      print('✅ All notes are synced');
      return;
    }

    print('📊 Found ${unsyncedNotes.length} unsynced notes');

    for (var note in unsyncedNotes) {
      // Check if note is already in queue
      final queue = _localStorage.getPendingOperations();
      final inQueue = queue.any((op) => op.entityId == note.id);

      if (!inQueue) {
        print('📝 Auto-queuing note: ${note.title} (${note.id})');

        await _syncManager.queueOperation(
          operationType: 'create',
          entityType: 'note',
          entityId: note.id,
          data: note.toMap(),
        );
      }
    }

    // Trigger sync
    await _syncManager.checkAndSync();
    await loadNotes();
  }

  Future<void> loadNotes() async {
    final notes = _localStorage.getAllNotes();
    print('📝 Loaded ${notes.length} notes from local storage');
    for (var note in notes) {
      print('  - ${note.title}: isSynced=${note.isSynced}');
    }
    state = notes;
  }

  Future<void> addNote(String title, String content) async {
    final note = Note(
      id: const Uuid().v4(),
      title: title,
      content: content,
      createdAt: DateTime.now(),
      updatedAt: DateTime.now(),
      isSynced: false,
    );

    print('\n📝 ADDING NEW NOTE');
    print('Title: ${note.title}');
    print('ID: ${note.id}');

    // Save locally
    await _localStorage.saveNote(note);
    print('✅ Note saved locally');

    // Verify save
    final savedNote = _localStorage.getNote(note.id);
    if (savedNote == null) {
      print('❌ Failed to save note!');
      return;
    }

    // Queue for sync with retry
    int queueAttempts = 0;
    bool queued = false;

    while (!queued && queueAttempts < 3) {
      queueAttempts++;
      print('⏳ Queue attempt $queueAttempts...');

      try {
        await _syncManager.queueOperation(
          operationType: 'create',
          entityType: 'note',
          entityId: note.id,
          data: note.toMap(),
        );

        // Verify it was queued
        final queue = _localStorage.getPendingOperations();
        queued = queue.any((op) => op.entityId == note.id);

        if (queued) {
          print('✅ Note successfully queued on attempt $queueAttempts');
        } else {
          print('⚠️ Note not in queue after attempt $queueAttempts');
        }
      } catch (e) {
        print('❌ Queue error: $e');
      }

      if (!queued) {
        await Future.delayed(Duration(milliseconds: 500 * queueAttempts));
      }
    }

    if (!queued) {
      print('❌ Failed to queue note after 3 attempts');
    }

    // Check queue size
    final queueSize = _localStorage.getPendingOperations().length;
    print('📊 Queue size now: $queueSize');

    // Reload UI
    await loadNotes();

    // Try to sync immediately
    await _syncManager.checkAndSync();

    // Monitor sync progress
    _syncManager.syncStatusStream
        .firstWhere((status) => status == SyncStatus.completed)
        .then((_) {
          final updatedNote = _localStorage.getNote(note.id);
          print('📌 Sync completed - isSynced: ${updatedNote?.isSynced}');
          loadNotes();
        });
  }

  Future<void> updateNote(Note note) async {
    final updatedNote = note.copyWith(
      updatedAt: DateTime.now(),
      isSynced: false,
    );

    await _localStorage.saveNote(updatedNote);
    await loadNotes();

    await _syncManager.queueOperation(
      operationType: 'update',
      entityType: 'note',
      entityId: note.id,
      data: updatedNote.toMap(),
    );
  }

  Future<void> likeNote(String noteId) async {
    await _syncManager.queueOperation(
      operationType: 'like',
      entityType: 'like',
      entityId: '${noteId}_like_${DateTime.now().millisecondsSinceEpoch}',
      data: {
        'noteId': noteId,
        'userId': 'current_user',
        'timestamp': DateTime.now().toIso8601String(),
      },
    );
  }

  Future<void> refreshFromRemote() async {
    _syncManager.processSyncQueue();
  }
}

final noteListNotifierProvider =
    StateNotifierProvider<NoteListNotifier, List<Note>>((ref) {
      final syncManager = ref.watch(syncManagerProvider);
      return NoteListNotifier(syncManager);
    });
