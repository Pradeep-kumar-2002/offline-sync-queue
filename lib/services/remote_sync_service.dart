import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:offline_sync_queue/models/sync_queue.dart';
import 'package:offline_sync_queue/services/local_storage_service.dart';


class RemoteSyncService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final LocalStorageService _localStorage = LocalStorageService();

  Future<bool> syncOperation(SyncOperation operation) async {
    print('\n🔥 SYNC ATTEMPT');
    print('Type: ${operation.operationType}');
    print('ID: ${operation.entityId}');

    try {
      // IMPORTANT: Include the ID in the data being saved
      final dataToSave = {
        ...operation.data,
        'id': operation.entityId,  // Make sure ID is included
        'syncedAt': DateTime.now().toIso8601String(),
      };
      
      print('📤 Data to save: $dataToSave');

      await _firestore
          .collection('notes')
          .doc(operation.entityId)
          .set(dataToSave);  // Save with ID included

      print('✅ Write successful');

      // Update local note
      if (operation.entityType == 'note') {
        final localNote = _localStorage.getNote(operation.entityId);
        if (localNote != null) {
          await _localStorage.saveNote(localNote.copyWith(isSynced: true));
          print('✅ Local note updated');
        }
      }

      return true;
    } catch (e) {
      print('❌ Error: $e');
      return false;
    }
  }
}