import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show Supabase;

import 'package:app/models/auth_user.dart';
import 'package:app/screens/event_card_preview_screen.dart';
import 'package:app/screens/events_screen.dart';
import 'package:app/screens/gallery_screen.dart';
import 'package:app/screens/login_screen.dart';
import 'package:app/screens/profile_screen.dart';
import 'package:app/screens/register_screen.dart';
import 'package:app/screens/start_screen.dart';
import 'package:app/theme/app_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await Supabase.initialize(
    url: 'https://enoriasmjmragxgmywgj.supabase.co',
    publishableKey: 'sb_publishable_pMRJ4QbmvxFNlkWIzc6O4w_2Ndk8p8E',
  );

  runApp(const PeewahApp());
}

class PeewahApp extends StatelessWidget {
  const PeewahApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Recomendador de Eventos Peewah',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      locale: const Locale('es'),
      supportedLocales: const [Locale('es')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      initialRoute: '/',
      routes: {
        '/': (context) => const StartScreen(),
        '/login': (context) => const LoginScreen(),
        '/registro': (context) => const RegisterScreen(),
        '/eventos': (context) => EventsScreen(
          user: ModalRoute.of(context)!.settings.arguments as AuthUser,
        ),
        '/perfil': (context) => ProfileScreen(
          user: ModalRoute.of(context)!.settings.arguments as AuthUser,
        ),
        '/galeria': (context) => const GalleryScreen(),
        '/vista-previa/tarjeta': (_) => const EventCardPreview(),
      },
    );
  }
}