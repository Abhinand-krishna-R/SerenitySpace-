import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';

// Feature Imports
import 'package:serenityspace/feature/admin/admin_home_page.dart';
import 'package:serenityspace/feature/home/psychologist_home_page.dart';
import 'package:serenityspace/feature/auth/login_page.dart';
import 'package:serenityspace/feature/auth/register_page.dart';
import 'package:serenityspace/feature/auth/auth_gate.dart';
import 'package:serenityspace/main_nav_bar.dart'; 
import 'package:serenityspace/feature/auth/forgot_password_page.dart'; // Ensure class name inside is ForgotPasswordPage

// Firebase Options
import 'firebase_options.dart'; 

const Color seedPurple = Color(0xFF673AB7); 

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Serenity Space',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: seedPurple),
        useMaterial3: true,
      ),
      // AuthGate handles the initial "Who am I?" check
      home: const AuthGate(),
      
      routes: {
        '/login': (context) => const LoginPage(),
        '/register': (context) => const RegisterPage(),
        '/forgotPassword': (context) => const ForgotPasswordScreen(), // specific fix
        
        // Main Navigation Wrappers
        '/mainNav': (context) => const MainNavBar(), 
        '/therapistNav': (context) => const PsychologistHomePage(),
        '/admin': (context) => const AdminHomePage(), 
      },
    );
  }
}