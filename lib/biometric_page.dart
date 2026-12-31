import 'package:flutter/material.dart';
import 'package:local_auth/local_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:firebase_auth/firebase_auth.dart';

import 'home_page.dart';
import 'login_page.dart';
import 'services/device_service.dart';
import 'widgets/app_motion.dart';
import 'widgets/mascan_logo.dart';

class BiometricPage extends StatefulWidget {
  const BiometricPage({super.key});

  @override
  State<BiometricPage> createState() => _BiometricPageState();
}

class _BiometricPageState extends State<BiometricPage> {
  final LocalAuthentication auth = LocalAuthentication();

  bool loading = true;

  @override
  void initState() {
    super.initState();

    checkState();
  }

  Future<void> checkState() async {
    final prefs = await SharedPreferences.getInstance();

    bool useAnother = prefs.getBool('useAnother') ?? false;

    if (!mounted) return;

    if (useAnother) {
      goLogin();
      return;
    }

    setState(() {
      loading = false;
    });
  }

  Future<void> loginWithBiometric() async {
    try {
      bool supported = await auth.isDeviceSupported();

      bool canCheck = await auth.canCheckBiometrics;

      if (!supported || !canCheck) {
        goHome();
        return;
      }

      bool authenticated = await auth.authenticate(
        localizedReason: 'تحقق من هويتك',
        options: const AuthenticationOptions(
          biometricOnly: true,
          stickyAuth: true,
        ),
      );

      if (authenticated && mounted) {
        goHome(biometric: true);
      }
    } catch (e) {
      debugPrint(e.toString());
    }
  }

  void goHome({bool biometric = false}) {
    DeviceService.recordLogin(biometric: biometric);

    Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder: (_) => const HomePage(),
      ),
    );
  }

  void goLogin() {
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder: (_) => const LoginPage(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (loading) {
      return const MascanSplash();
    }

    return Scaffold(
      backgroundColor: const Color(
        0xff0f172a,
      ),
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const PulseRings(
              child: Icon(
                Icons.fingerprint,
                color: Colors.amber,
                size: 110,
              ),
            ),
            const SizedBox(height: 25),
            const Text(
              'تسجيل بالبصمة',
              style: TextStyle(
                color: Colors.white,
                fontSize: 28,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 15),
            const Text(
              'قم بتأكيد هويتك للمتابعة',
              style: TextStyle(
                color: Colors.white70,
                fontSize: 15,
              ),
            ),
            const SizedBox(height: 40),
            SizedBox(
              width: 260,
              height: 55,
              child: ElevatedButton.icon(
                onPressed: loginWithBiometric,
                icon: const Icon(
                  Icons.fingerprint,
                ),
                label: const Text(
                  'فتح بالبصمة',
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.amber,
                  foregroundColor: Colors.black,
                ),
              ),
            ),
            const SizedBox(height: 20),
            TextButton(
              onPressed: () async {
                final prefs = await SharedPreferences.getInstance();

                await prefs.setBool(
                  'useAnother',
                  true,
                );

                // ✅ تسجيل خروج فعلي؛ سابقاً يبقى الحساب مسجلاً
                // وتُتجاوز شاشة البصمة في كل تشغيل لاحق
                await FirebaseAuth.instance.signOut();

                if (!mounted) return;

                goLogin();
              },
              child: const Text(
                'استخدام حساب آخر',
                style: TextStyle(
                  color: Colors.white,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
