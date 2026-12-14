import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:firebase_core/firebase_core.dart';
import 'config/app_config.dart';
import 'firebase_options.dart';
import 'providers/app_state.dart';
import 'controllers/vox_navigation_controller.dart';
import 'theme/vox_theme.dart';
import 'screens/main_shell_screen.dart';
import 'screens/profile/vip_club_screen.dart';

import 'package:firebase_auth/firebase_auth.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  String? firebaseInitError;

  try {
    final app = await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
    debugPrint('================================================================');
    debugPrint('[VOX LIVE Init] Firebase App Initialized: name="${app.name}"');
    debugPrint('[VOX LIVE Init] Active Firebase.app().options.projectId: "${app.options.projectId}"');
    debugPrint('[VOX LIVE Init] Active Firebase.app().options.authDomain: "${app.options.authDomain}"');
    debugPrint('[VOX LIVE Init] Active FirebaseAuth.instance.app.options.projectId: "${FirebaseAuth.instance.app.options.projectId}"');
    debugPrint('[VOX LIVE Init] Expected Target Project ID: "${VoxAppConfig.firebaseProjectId}"');
    VoxAppConfig.validateProjectIdentity(app.options.projectId);
    debugPrint('================================================================');
  } catch (e) {
    debugPrint('[VOX LIVE] Firebase initialization error: $e');
    firebaseInitError = e.toString();
  }

  if (firebaseInitError != null) {
    runApp(FirebaseConfigErrorApp(errorMessage: firebaseInitError));
    return;
  }

  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => AppState()),
        ChangeNotifierProvider(create: (_) => VoxNavigationController(initialTab: VoxNavTab.room)),
      ],
      child: const VoxLiveApp(),
    ),
  );
}

/// Fallback screen rendered safely if Firebase initialization encounters a missing
/// project configuration or platform credentials error, preventing uncaught runtime crashes.
class FirebaseConfigErrorApp extends StatelessWidget {
  final String errorMessage;

  const FirebaseConfigErrorApp({super.key, required this.errorMessage});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'VOX LIVE - Configuration Error',
      debugShowCheckedModeBanner: false,
      theme: ThemeData.dark().copyWith(
        scaffoldBackgroundColor: const Color(0xFF0F0C20),
      ),
      home: Scaffold(
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24.0),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Container(
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: const Color(0xFF140F2D),
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(color: const Color(0xFFEF4444).withValues(alpha: 0.5)),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFFEF4444).withValues(alpha: 0.15),
                      blurRadius: 20,
                      offset: const Offset(0, 8),
                    ),
                  ],
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.cloud_off_rounded, color: Color(0xFFEF4444), size: 54),
                    const SizedBox(height: 16),
                    const Text(
                      'Firebase Connection Error',
                      style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 10),
                    const Text(
                      'Target Firebase Project: vox-live-48978',
                      style: TextStyle(color: Color(0xFF00E5FF), fontSize: 12, fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: const Color(0xFF0F0C20),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: Colors.white12),
                      ),
                      child: Text(
                        errorMessage,
                        style: const TextStyle(color: Color(0xFFFFB4C2), fontSize: 11, fontFamily: 'monospace'),
                        maxLines: 6,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(height: 20),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF8A2BE2),
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                        ),
                        icon: const Icon(Icons.refresh_rounded, size: 18),
                        label: const Text('Retry Connection', style: TextStyle(fontWeight: FontWeight.bold)),
                        onPressed: () => main(),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// ============================================================================
/// VOX LIVE - Production-Grade Modular Flutter Application
/// Complete mobile client matching the VOX LIVE web application:
/// 1. Dark Violet Gradient Theme (#0F0C20 to #1A1235)
/// 2. 4-Tab Navigation (Discover, Room, Message, Mine) with VoxNavigationController
/// 3. Live Audio Voice Stage with 15 Armchair Seats & animated waves
/// 4. Outfit Store with Frames, Vehicles & Owner Free Grant privilege engine
/// 5. Lucky Gift Animations & Combo Effects (Lucky Wheel removed from initial launch)
/// 6. Wallet Recharge Sheet with instant coins & diamond rewards
/// ============================================================================
class VoxLiveApp extends StatelessWidget {
  const VoxLiveApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'VOX LIVE',
      debugShowCheckedModeBanner: false,
      themeMode: ThemeMode.dark,
      theme: VoxTheme.darkTheme,
      home: const MainShellScreen(),
      routes: {
        VipClubScreen.routeName: (_) => const VipClubScreen(),
      },
    );
  }
}
