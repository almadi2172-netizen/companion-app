import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:workmanager/workmanager.dart';

import 'core/utils/app_constants.dart';
import 'core/utils/notification_helper.dart';
import 'core/database/memory_db.dart';
import 'features/ai_engine/background/background_worker.dart';
import 'features/ai_engine/services/model_manager.dart';
import 'features/character/controllers/background_theme_controller.dart';
import 'features/character/controllers/character_controller.dart';
import 'features/character/presentation/character_screen.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // 1. Notifications
  await NotificationHelper().init();

  // 2. Database — ensure it is open and migrated before any access
  await MemoryDatabase().database;

  // 3. WorkManager background tasks
  await Workmanager().initialize(callbackDispatcher, isInDebugMode: false);
  await Workmanager().registerPeriodicTask(
    AppConstants.backgroundTaskName,
    AppConstants.backgroundTaskTag,
    // WorkManager minimum interval is 15 minutes; we use 3 hours.
    frequency: const Duration(hours: 3),
    constraints: Constraints(
      networkType: NetworkType.not_required,
    ),
  );

  runApp(const CompanionApp());
}

class CompanionApp extends StatelessWidget {
  const CompanionApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider<ModelManager>(create: (_) => ModelManager()),
        ChangeNotifierProvider<BackgroundThemeController>(
          create: (_) => BackgroundThemeController(),
        ),
        ChangeNotifierProxyProvider<ModelManager, CharacterController>(
          create: (ctx) =>
              CharacterController(modelManager: ctx.read<ModelManager>()),
          update: (ctx, manager, prev) =>
              prev ?? CharacterController(modelManager: manager),
        ),
      ],
      child: MaterialApp(
        title: 'AI Companion',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF2196F3)),
          useMaterial3: true,
          fontFamily: 'Roboto',
        ),
        home: const CharacterScreen(),
      ),
    );
  }
}
