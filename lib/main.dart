import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:offline_sync_queue/firebase_options.dart';
import 'package:offline_sync_queue/pages/notes_page.dart';
import 'package:offline_sync_queue/services/local_storage_service.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  print('🚀 Starting app...');

  try {
    // Initialize Firebase
    print('📱 Initializing Firebase...');
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
    print('✅ Firebase initialized successfully');

    // Initialize Hive
    print('📦 Initializing Hive...');
    await LocalStorageService.init();
    print('✅ Hive initialized successfully');
  } catch (e, stackTrace) {
    print('❌ Initialization error: $e');
    print('📚 Stack trace: $stackTrace');
  }

  runApp(const ProviderScope(child: MyApp()));
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Offline Sync Queue',
      theme: ThemeData(primarySwatch: Colors.blue, useMaterial3: true),
      home: const NotesPage(),
    );
  }
}
