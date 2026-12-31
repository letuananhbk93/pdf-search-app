import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'screens/login_screen.dart';
import 'screens/home_screen.dart';
import 'screens/search_screen.dart';
import 'screens/colors_screen.dart';
import 'screens/dims_screen.dart';
import 'screens/logo_search_screen.dart';
import 'screens/timeline_screen.dart';
import 'screens/qc_standards_screen.dart';
import 'screens/about_lacquer_screen.dart';
import 'screens/other_lacquer_documents.dart';
import 'theme/app_theme.dart';
import 'services/background_service.dart';


void main() {
  WidgetsFlutterBinding.ensureInitialized();
  // Saved custom backgrounds load in the background. The first frame uses the default images meanwhile.
  BackgroundService.instance.loadSaved();
  runApp(const ProviderScope(child: MyApp()));
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'TLC DRAWINGS SEARCH APP',
      theme: AppTheme.light,
      initialRoute: '/',
      routes: {
        '/': (context) => const LoginScreen(),
        '/main': (context) => const HomeScreen(),
        '/search': (context) => const SearchScreen(),
        '/colors': (context) => const ColorsScreen(),
        '/dims': (context) => const DimsScreen(),
        '/logo': (context) => const LogoSearchScreen(),
        '/projects': (context) => const TimelineScreen(),
        '/qc': (context) => const QcStandardsScreen(),
        '/about-lacquer': (context) => const AboutLacquerScreen(),
        '/other-documents': (context) => const OtherLacquerDocumentsScreen(),
      },
    );
  }
}