import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import 'home_page.dart';
import 'services/device_service.dart';
import 'widgets/app_motion.dart';

class WaitingApprovalPage extends StatelessWidget {
  const WaitingApprovalPage({super.key});

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<String>(
      future: DeviceService.getDeviceId(),
      builder: (context, snapshot) {
        if (!snapshot.hasData) {
          return const Scaffold(
            body: Center(
              child: CircularProgressIndicator(),
            ),
          );
        }

        final uid = FirebaseAuth.instance.currentUser?.uid ?? '';

        final deviceId = snapshot.data!;

        return StreamBuilder<DocumentSnapshot>(
          stream: FirebaseFirestore.instance
              .collection('users')
              .doc(uid)
              .collection('trusted_devices')
              .doc(deviceId)
              .snapshots(),
          builder: (context, deviceSnapshot) {
            if (!deviceSnapshot.hasData) {
              return const Scaffold(
                body: Center(
                  child: CircularProgressIndicator(),
                ),
              );
            }

            final doc = deviceSnapshot.data!;

            if (!doc.exists) {
              WidgetsBinding.instance.addPostFrameCallback((_) async {
                await FirebaseAuth.instance.signOut();
              });

              return const Scaffold(
                body: Center(
                  child: Text(
                    'تم حذف هذا الجهاز',
                  ),
                ),
              );
            }

            final data = doc.data() as Map<String, dynamic>?;

            if (data == null) {
              return const Scaffold(
                body: Center(
                  child: CircularProgressIndicator(),
                ),
              );
            }

            final approved = data['approved'] == true;

            final blocked = data['blocked'] == true;

            if (approved) {
              WidgetsBinding.instance.addPostFrameCallback((_) {
                // منع فتح الرئيسية مرتين إذا تحدّث مستند الجهاز أثناء الانتقال
                if (!context.mounted) return;
                if (ModalRoute.of(context)?.isCurrent != true) return;

                DeviceService.recordLogin();
                Navigator.pushAndRemoveUntil(
                  context,
                  MaterialPageRoute(
                    builder: (_) => const HomePage(),
                  ),
                  (route) => false,
                );
              });
            }

            if (blocked) {
              WidgetsBinding.instance.addPostFrameCallback((_) async {
                await FirebaseAuth.instance.signOut();

                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('تم رفض هذا الجهاز'),
                    ),
                  );
                }
              });
            }

            return Scaffold(
              backgroundColor: const Color(0xff071330),
              body: Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      PulseRings(
                        size: 190,
                        child: Container(
                          padding: const EdgeInsets.all(24),
                          decoration: BoxDecoration(
                            color: Colors.blue.withOpacity(0.08),
                            shape: BoxShape.circle,
                          ),
                          child: const CircularProgressIndicator(),
                        ),
                      ),
                      const SizedBox(height: 30),
                      const Text(
                        'بانتظار موافقة الجهاز الأساسي',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 24,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        'سيتم تفعيل هذا الجهاز تلقائيًا بعد الموافقة عليه',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: Colors.white.withOpacity(0.7),
                          fontSize: 16,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }
}
