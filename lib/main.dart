import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import 'auth_service.dart';
import 'auth_widgets.dart';
import 'role_gate.dart';
import 'welcome.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    //initialize firebase
    await AuthService.initializeFirebase();
  } catch (_) {
    //allow ui preview before setup
  }
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    final user = AuthService.firebaseReady
        ? FirebaseAuth.instance.currentUser
        : null;
    return MaterialApp(
      title: 'PrintPick',
      debugShowCheckedModeBanner: false,
      theme: buildPrintPickTheme(),
      home: user == null ? const WelcomePage() : RoleGate(user: user),
    );
  }
}
