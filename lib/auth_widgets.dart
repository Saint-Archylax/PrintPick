import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

const backgroundColor = Color(0xFFF5F6F8);
const primaryColor = Color(0xFF087F79);
const accentTextColor = Color(0xFF076F6A);
const primaryTextColor = Color(0xFF172033);
const mutedColor = Color(0xFF607087);
const panelColor = Color(0xFFFFFFFF);
const borderColor = Color(0xFFE0E4EA);
const accentSurfaceColor = Color(0xFFE8F4F2);

ThemeData buildPrintPickTheme() {
  return ThemeData(
    brightness: Brightness.light,
    scaffoldBackgroundColor: backgroundColor,
    dividerColor: borderColor,
    appBarTheme: const AppBarTheme(
      backgroundColor: backgroundColor,
      foregroundColor: primaryTextColor,
      elevation: 0,
      systemOverlayStyle: SystemUiOverlayStyle(
        statusBarColor: backgroundColor,
        statusBarIconBrightness: Brightness.dark,
        statusBarBrightness: Brightness.light,
        systemNavigationBarColor: backgroundColor,
        systemNavigationBarIconBrightness: Brightness.dark,
        systemNavigationBarDividerColor: backgroundColor,
      ),
    ),
    colorScheme: ColorScheme.fromSeed(
      seedColor: primaryColor,
      brightness: Brightness.light,
      primary: primaryColor,
      onPrimary: Colors.white,
      secondary: primaryColor,
      surface: panelColor,
      onSurface: primaryTextColor,
      error: const Color(0xFFB42332),
    ),
  );
}

void showMessage(BuildContext context, String message) {
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
}

Widget buildLoginButton({
  required double width,
  required bool busy,
  required VoidCallback onPressed,
}) {
  return Container(
    width: width,
    constraints: const BoxConstraints(minHeight: 48),
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(40),
      color: primaryColor,
    ),
    child: ElevatedButton(
      onPressed: busy ? null : onPressed,
      style: ElevatedButton.styleFrom(
        backgroundColor: Colors.transparent,
        shadowColor: Colors.transparent,
        foregroundColor: Colors.white,
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(40)),
      ),
      child: Text(
        busy ? 'Please wait...' : 'Login',
        textAlign: TextAlign.center,
        style: const TextStyle(fontSize: 16),
      ),
    ),
  );
}

Widget buildRegisterLink(BuildContext context, bool busy) {
  return Wrap(
    alignment: WrapAlignment.center,
    crossAxisAlignment: WrapCrossAlignment.center,
    spacing: 6,
    children: [
      const Text(
        'Don\u2019t have an account?',
        textAlign: TextAlign.center,
        style: TextStyle(color: mutedColor, fontSize: 14),
      ),
      TextButton(
        onPressed: busy
            ? null
            : () => showMessage(
                context,
                'Registration is currently unavailable.',
              ),
        style: TextButton.styleFrom(
          foregroundColor: accentTextColor,
          padding: EdgeInsets.zero,
          minimumSize: const Size(0, 48),
        ),
        child: const Text(
          'Register here.',
          style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
        ),
      ),
    ],
  );
}

Widget buildGoogleSection({
  required bool busy,
  required VoidCallback onPressed,
}) {
  return SizedBox(
    width: 276,
    child: Column(
      children: [
        const Row(
          children: [
            Expanded(child: Divider(color: borderColor)),
            Padding(
              padding: EdgeInsets.symmetric(horizontal: 12),
              child: Text('Or continue with', style: TextStyle(fontSize: 14)),
            ),
            Expanded(child: Divider(color: borderColor)),
          ],
        ),
        const SizedBox(height: 22),
        SizedBox(
          width: 276,
          child: TextButton.icon(
            onPressed: busy ? null : onPressed,
            style: TextButton.styleFrom(
              foregroundColor: primaryTextColor,
              backgroundColor: panelColor,
              minimumSize: const Size(0, 48),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              side: const BorderSide(color: borderColor),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(40),
              ),
            ),
            icon: Image.asset(
              'assets/images/google_logo.png',
              width: 18,
              height: 18,
            ),
            label: const Text(
              'Continue with Google',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 16),
            ),
          ),
        ),
        if (busy)
          const Padding(
            padding: EdgeInsets.only(top: 12),
            child: SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(),
            ),
          ),
      ],
    ),
  );
}
