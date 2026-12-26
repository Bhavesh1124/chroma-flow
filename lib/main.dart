import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'core/game_manager.dart';
import 'core/level_manager.dart';
import 'services/audio_manager.dart';
import 'services/save_manager.dart';
import 'ui/screens/home_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
    DeviceOrientation.portraitDown,
  ]);
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.dark,
    ),
  );

  final gameManager = GameManager(
    levelManager: LevelManager(),
    saveManager: SaveManager(),
    audioManager: AudioManager(),
  );
  await gameManager.initialize();

  runApp(ChromaFlowApp(gameManager: gameManager));
}

class ChromaFlowApp extends StatefulWidget {
  final GameManager gameManager;

  const ChromaFlowApp({super.key, required this.gameManager});

  @override
  State<ChromaFlowApp> createState() => _ChromaFlowAppState();
}

class _ChromaFlowAppState extends State<ChromaFlowApp>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    widget.gameManager.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached) {
      widget.gameManager.saveManager.save();
      widget.gameManager.audioManager.stopBgm();
    } else if (state == AppLifecycleState.resumed) {
      widget.gameManager.audioManager.syncBgm();
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.gameManager,
      builder: (context, _) {
        final t = widget.gameManager.theme;
        return MaterialApp(
          title: 'CHROMA FLOW',
          debugShowCheckedModeBanner: false,
          theme: ThemeData(
            useMaterial3: true,
            scaffoldBackgroundColor: t.background,
            colorScheme: ColorScheme.fromSeed(
              seedColor: t.primaryButton,
              surface: t.surface,
            ),
          ),
          home: HomeScreen(gameManager: widget.gameManager),
        );
      },
    );
  }
}
