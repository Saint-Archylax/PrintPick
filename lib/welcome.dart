import 'package:flutter/material.dart';

import 'auth_service.dart';
import 'auth_widgets.dart';
import 'firebase_diagnostics.dart';
import 'role_gate.dart';
import 'login.dart';

class WelcomePage extends StatefulWidget {
  const WelcomePage({super.key});

  @override
  State<WelcomePage> createState() => _WelcomePageState();
}

class _WelcomePageState extends State<WelcomePage> {
  final AuthService service = AuthService();
  bool busy = false;

  Future<void> openLogin() async {
    if (busy) return;
    setState(() => busy = true);
    try {
      //go to login page
      final user = await Navigator.push(
        context,
        MaterialPageRoute(builder: (context) => const LoginPage()),
      );
      if (!mounted || user == null) return;
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (context) => RoleGate(user: user)),
      );
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> googleLogin() async {
    if (busy) return;
    logGoogleAuth('welcome.button', 'pressed');
    setState(() => busy = true);
    try {
      final user = await service.signInWithGoogle();
      if (!mounted) return;
      if (user == null) {
        showMessage(context, 'Google sign-in was cancelled.');
      } else {
        //check user role
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (context) => RoleGate(user: user)),
        );
      }
    } catch (error) {
      if (mounted) showMessage(context, authenticationMessage(error));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(toolbarHeight: 0, backgroundColor: backgroundColor),
      body: SingleChildScrollView(
        child: Center(
          child: SizedBox(
            width: 360,
            child: Column(
              children: [
                const SizedBox(height: 69),
                Image.asset(
                  'assets/images/printpick_logo.png.png',
                  width: 225,
                  height: 217,
                ),
                const SizedBox(height: 10),
                buildSlogan(),
                const SizedBox(height: 105),
                buildLoginButton(width: 276, busy: busy, onPressed: openLogin),
                const SizedBox(height: 7),
                buildRegisterLink(context, busy),
                const SizedBox(height: 106),
                buildGoogleSection(busy: busy, onPressed: googleLogin),
                const SizedBox(height: 56),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget buildSlogan() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        children: [
          //adjust slogan spacing
          Wrap(
            alignment: WrapAlignment.center,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 6,
            children: [
              buildSloganPhrase('Upload', 'your file.', accentTextColor),
              buildSloganPhrase('Print', 'with ease.', accentTextColor),
            ],
          ),
          const SizedBox(height: 6),
          buildSloganPhrase('Pick up', 'anytime.', accentTextColor),
        ],
      ),
    );
  }

  Widget buildSloganPhrase(String highlight, String text, Color color) {
    return Wrap(
      alignment: WrapAlignment.center,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Text(
          highlight,
          style: TextStyle(
            color: color,
            fontSize: 18,
            fontWeight: FontWeight.bold,
          ),
        ),
        Text(' $text', style: const TextStyle(fontSize: 16)),
      ],
    );
  }
}
