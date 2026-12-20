import 'package:flutter/material.dart';

import 'auth_service.dart';
import 'auth_widgets.dart';
import 'firebase_diagnostics.dart';

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final AuthService service = AuthService();
  final TextEditingController emailController = TextEditingController();
  final TextEditingController passwordController = TextEditingController();
  bool busy = false;
  bool rememberMe = false;

  @override
  void dispose() {
    emailController.dispose();
    passwordController.dispose();
    super.dispose();
  }

  Future<void> login() async {
    if (busy) return;
    final email = emailController.text.trim();
    //check user input
    final error = validateEmail(email);
    if (error != null) {
      showMessage(context, error);
      return;
    }
    if (passwordController.text.isEmpty) {
      showMessage(context, 'Please enter your password.');
      return;
    }
    setState(() => busy = true);
    try {
      final user = await service.login(email, passwordController.text);
      if (!mounted) return;
      if (user == null) {
        showMessage(context, 'Sign-in could not finish. Please try again.');
      } else {
        passwordController.clear();
        //go to landing page
        Navigator.pop(context, user);
      }
    } catch (error) {
      if (mounted) showMessage(context, authenticationMessage(error));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> googleLogin() async {
    if (busy) return;
    logGoogleAuth('login.button', 'pressed');
    setState(() => busy = true);
    try {
      final user = await service.signInWithGoogle();
      if (!mounted) return;
      if (user == null) {
        showMessage(context, 'Google sign-in was cancelled.');
      } else {
        passwordController.clear();
        Navigator.pop(context, user);
      }
    } catch (error) {
      if (mounted) showMessage(context, authenticationMessage(error));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> resetPassword() async {
    if (busy) return;
    final email = emailController.text.trim();
    final error = validateEmail(email);
    if (error != null) {
      showMessage(
        context,
        'Enter a valid email above to request a reset link.',
      );
      return;
    }
    setState(() => busy = true);
    try {
      await service.resetPassword(email);
      if (mounted) {
        showMessage(
          context,
          'If this email has an account, check your inbox for the reset link.',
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
      appBar: AppBar(
        toolbarHeight: 0,
        backgroundColor: backgroundColor,
        automaticallyImplyLeading: false,
      ),
      body: SingleChildScrollView(
        child: Center(
          child: SizedBox(
            width: 400,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 16),
                Padding(
                  padding: const EdgeInsets.only(left: 20),
                  child: IconButton(
                    tooltip: 'Back to Welcome',
                    onPressed: busy ? null : () => Navigator.pop(context),
                    icon: const Icon(
                      Icons.arrow_circle_left_outlined,
                      size: 32,
                    ),
                  ),
                ),
                const SizedBox(height: 24),
                const Padding(
                  padding: EdgeInsets.only(left: 20),
                  child: Text(
                    'Welcome!',
                    style: TextStyle(fontSize: 26, fontWeight: FontWeight.bold),
                  ),
                ),
                const SizedBox(height: 24),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: buildLoginCard(),
                ),
                const SizedBox(height: 80),
                Center(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 44),
                    child: buildGoogleSection(
                      busy: busy,
                      onPressed: googleLogin,
                    ),
                  ),
                ),
                const SizedBox(height: 56),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget buildLoginCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
      decoration: BoxDecoration(
        color: panelColor,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: borderColor),
      ),
      child: Column(
        children: [
          const Text(
            'Login',
            style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 24),
          TextField(
            controller: emailController,
            enabled: !busy,
            keyboardType: TextInputType.emailAddress,
            style: const TextStyle(fontSize: 16),
            decoration: const InputDecoration(
              hintText: 'Email',
              hintStyle: TextStyle(fontSize: 16, color: mutedColor),
              contentPadding: EdgeInsets.symmetric(vertical: 14),
              enabledBorder: UnderlineInputBorder(
                borderSide: BorderSide(color: borderColor),
              ),
              focusedBorder: UnderlineInputBorder(
                borderSide: BorderSide(color: primaryColor, width: 2),
              ),
              suffixIcon: Icon(Icons.email, size: 20, color: mutedColor),
            ),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: passwordController,
            enabled: !busy,
            //hide password
            obscureText: true,
            style: const TextStyle(fontSize: 16),
            decoration: const InputDecoration(
              hintText: 'Password',
              hintStyle: TextStyle(fontSize: 16, color: mutedColor),
              contentPadding: EdgeInsets.symmetric(vertical: 14),
              enabledBorder: UnderlineInputBorder(
                borderSide: BorderSide(color: borderColor),
              ),
              focusedBorder: UnderlineInputBorder(
                borderSide: BorderSide(color: primaryColor, width: 2),
              ),
              suffixIcon: Icon(Icons.lock, size: 20, color: mutedColor),
            ),
          ),
          const SizedBox(height: 8),
          //show remember me
          TextButton(
            onPressed: busy
                ? null
                : () {
                    setState(() => rememberMe = !rememberMe);
                    showMessage(context, 'This preference is not saved yet.');
                  },
            style: TextButton.styleFrom(
              padding: EdgeInsets.zero,
              minimumSize: const Size(0, 44),
              foregroundColor: primaryTextColor,
            ),
            child: Row(
              children: [
                Icon(
                  rememberMe ? Icons.check_box : Icons.check_box_outline_blank,
                  size: 18,
                  color: mutedColor,
                ),
                const SizedBox(width: 12),
                const Expanded(
                  child: Text(
                    'Remember Me',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.normal,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          buildLoginButton(width: 276, busy: busy, onPressed: login),
          const SizedBox(height: 8),
          TextButton(
            onPressed: busy ? null : resetPassword,
            child: const Text(
              'Forgot Password?',
              style: TextStyle(
                fontSize: 14,
                color: accentTextColor,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          const SizedBox(height: 16),
          buildRegisterLink(context, busy),
        ],
      ),
    );
  }
}
