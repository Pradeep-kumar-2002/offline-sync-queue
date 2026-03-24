import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';
import 'package:offline_sync_queue/models/note.dart';
import 'package:offline_sync_queue/models/sync_queue.dart';
import 'package:offline_sync_queue/providers/note_provider.dart';
import 'package:offline_sync_queue/services/local_storage_service.dart';

class NotesPage extends ConsumerStatefulWidget {
  const NotesPage({super.key});

  @override
  ConsumerState<NotesPage> createState() => _NotesPageState();
}

class _NotesPageState extends ConsumerState<NotesPage> {
  final _titleController = TextEditingController();
  final _contentController = TextEditingController();

  @override
  void initState() {
    super.initState();
    // Start sync manager
    Future.microtask(() {
      if (mounted) {
        ref.read(syncManagerProvider).startListening();
      }
    });
  }

  void _resetSyncStatus() {
    print('🔄 Resetting sync status');

    // Force sync status to completed
    ref.read(syncManagerProvider).syncStatusStream.isBroadcast;
    ref.refresh(syncStatusProvider);
    ref.refresh(noteListNotifierProvider);

    // Force UI rebuild
    setState(() {});

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Sync status reset'),
        duration: Duration(seconds: 1),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final notes = ref.watch(noteListNotifierProvider);
    final syncStatusAsync = ref.watch(syncStatusProvider);
    final syncStatus = syncStatusAsync.value;

    // DEBUG: Print current status
    print('📊 UI Build - Sync Status: $syncStatus');
    print('📊 UI Build - Notes count: ${notes.length}');

    return Scaffold(
      appBar: AppBar(
        title: const Text('Offline Notes'),
        actions: [
          IconButton(
            icon: const Icon(Icons.bug_report),
            onPressed: _debugPrintQueue,
          ),
          Padding(
            padding: const EdgeInsets.all(8.0),
            child: _buildSyncIndicator(syncStatus),
          ),
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: () {
              ref.read(noteListNotifierProvider.notifier).refreshFromRemote();
            },
          ),
        ],
      ),
      body: Column(
        children: [
          _buildQueueSizeIndicator(),
          Expanded(
            child:
                notes.isEmpty
                    ? const Center(child: Text('No notes yet. Add one!'))
                    : ListView.builder(
                      itemCount: notes.length,
                      itemBuilder: (context, index) {
                        final note = notes[index];
                        return _buildNoteCard(note);
                      },
                    ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: _showAddNoteDialog,
        child: const Icon(Icons.add),
      ),
    );
  }

  void _debugPrintQueue() async {
    final localStorage = LocalStorageService();
    final pendingOps = localStorage.getPendingOperations();

    print('\n🔍 === QUEUE DEBUG ===');
    print('Total pending: ${pendingOps.length}');

    for (var i = 0; i < pendingOps.length; i++) {
      final op = pendingOps[i];
      print('\n--- Operation ${i + 1} ---');
      print('ID: ${op.id}');
      print('Type: ${op.operationType}');
      print('Entity Type: ${op.entityType}');
      print('Entity ID: ${op.entityId}');
      print('Status: ${op.status}');
      print('Retry Count: ${op.retryCount}');
      print('Data: ${op.data}');
    }
    print('🔍 === END DEBUG ===\n');
  }

  Widget _buildSyncIndicator(SyncStatus? status) {
    // Get queue size to determine if we should show loading
    final localStorage = LocalStorageService();
    final queueSize = localStorage.getPendingOperations().length;

    // Only show loading if there are pending operations AND status is processing
    if (status == SyncStatus.processing && queueSize > 0) {
      return const SizedBox(
        width: 24,
        height: 24,
        child: CircularProgressIndicator(strokeWidth: 2),
      );
    }

    // If queue is empty but status is processing, reset it
    if (queueSize == 0 && status == SyncStatus.processing) {
      print('🔄 Resetting stuck processing status');
      Future.microtask(() {
        ref.read(syncManagerProvider).syncStatusStream.isBroadcast;
      });
    }

    IconData icon;
    Color color;

    switch (status) {
      case SyncStatus.completed:
        icon = Icons.check_circle;
        color = Colors.green;
        break;
      case SyncStatus.failed:
        icon = Icons.error;
        color = Colors.red;
        break;
      default:
        icon = Icons.sync;
        color = Colors.grey;
    }

    return Icon(icon, color: color, size: 24);
  }

  Widget _buildQueueSizeIndicator() {
    return Consumer(
      builder: (context, ref, child) {
        final syncManager = ref.watch(syncManagerProvider);

        // Get actual queue size
        final localStorage = LocalStorageService();
        final queueSize = localStorage.getPendingOperations().length;

        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          color: Colors.grey[200],
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Pending Sync: $queueSize',
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
              ElevatedButton(
                onPressed: () {
                  syncManager.processSyncQueue();
                  // Reset sync status after button press
                  _resetSyncStatus();
                },
                child: const Text('Sync Now'),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildNoteCard(Note note) {
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: ListTile(
        title: Text(
          note.title,
          style: TextStyle(
            fontWeight: note.isSynced ? FontWeight.normal : FontWeight.bold,
          ),
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(note.content),
            const SizedBox(height: 4),
            Row(
              children: [
                Icon(
                  note.isSynced ? Icons.cloud_done : Icons.cloud_off,
                  size: 16,
                  color: note.isSynced ? Colors.green : Colors.orange,
                ),
                const SizedBox(width: 4),
                Text(
                  'Updated: ${DateFormat.yMMMd().add_jm().format(note.updatedAt)}',
                  style: const TextStyle(fontSize: 12),
                ),
              ],
            ),
          ],
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (!note.isSynced)
              IconButton(
                icon: const Icon(Icons.sync, color: Colors.blue),
                onPressed: () {
                  print('🔄 Manually syncing note: ${note.id}');
                  ref.read(syncManagerProvider).processSyncQueue();
                },
              ),
            IconButton(
              icon: const Icon(Icons.favorite_border),
              onPressed: () {
                ref.read(noteListNotifierProvider.notifier).likeNote(note.id);
              },
            ),
            IconButton(
              icon: const Icon(Icons.edit),
              onPressed: () => _showEditNoteDialog(note),
            ),
          ],
        ),
      ),
    );
  }

  void _showAddNoteDialog() {
    showDialog(
      context: context,
      builder:
          (context) => AlertDialog(
            title: const Text('Add Note'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: _titleController,
                  decoration: const InputDecoration(labelText: 'Title'),
                ),
                TextField(
                  controller: _contentController,
                  decoration: const InputDecoration(labelText: 'Content'),
                  maxLines: 3,
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () {
                  _titleController.clear();
                  _contentController.clear();
                  Navigator.pop(context);
                },
                child: const Text('Cancel'),
              ),
              ElevatedButton(
                onPressed: () {
                  if (_titleController.text.isNotEmpty) {
                    ref
                        .read(noteListNotifierProvider.notifier)
                        .addNote(
                          _titleController.text,
                          _contentController.text,
                        );
                    _titleController.clear();
                    _contentController.clear();
                    Navigator.pop(context);
                  }
                },
                child: const Text('Add'),
              ),
            ],
          ),
    );
  }

  void _showEditNoteDialog(Note note) {
    _titleController.text = note.title;
    _contentController.text = note.content;

    showDialog(
      context: context,
      builder:
          (context) => AlertDialog(
            title: const Text('Edit Note'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: _titleController,
                  decoration: const InputDecoration(labelText: 'Title'),
                ),
                TextField(
                  controller: _contentController,
                  decoration: const InputDecoration(labelText: 'Content'),
                  maxLines: 3,
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () {
                  _titleController.clear();
                  _contentController.clear();
                  Navigator.pop(context);
                },
                child: const Text('Cancel'),
              ),
              ElevatedButton(
                onPressed: () {
                  final updatedNote = note.copyWith(
                    title: _titleController.text,
                    content: _contentController.text,
                  );
                  ref
                      .read(noteListNotifierProvider.notifier)
                      .updateNote(updatedNote);
                  _titleController.clear();
                  _contentController.clear();
                  Navigator.pop(context);
                },
                child: const Text('Update'),
              ),
            ],
          ),
    );
  }

  @override
  void dispose() {
    _titleController.dispose();
    _contentController.dispose();
    super.dispose();
  }
}
