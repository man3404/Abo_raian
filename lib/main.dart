import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'firebase_options.dart';
import 'notification_service.dart';
import 'login_page.dart';
import 'notifications_page.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
// ignore: unused_import
import 'home_page.dart';
import 'biometric_page.dart';
import 'package:flutter/foundation.dart';

// ✅ نظام الأجهزة
import 'services/device_service.dart';
import 'waiting_approval_page.dart';
import 'services/activity_tracker.dart';
import 'widgets/app_motion.dart';
import 'widgets/mascan_logo.dart';

final FlutterLocalNotificationsPlugin flutterLocalNotificationsPlugin =
    FlutterLocalNotificationsPlugin();

const AndroidNotificationChannel channel = AndroidNotificationChannel(
  'high_importance_channel',
  'High Importance Notifications',
  description: 'This channel is used for important notifications.',
  importance: Importance.high,
);

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  try {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );

    debugPrint(
      '✅ Firebase initialized successfully',
    );
  } catch (e) {
    debugPrint(
      '❌ Firebase initialization error: $e',
    );
  }

  try {
    // ✅ تهيئة الإشعارات

    final notificationService = NotificationService();

    await notificationService.initialize();

    await notificationService.requestPermissions();

    // ✅ إنشاء قناة الإشعارات

    if (!kIsWeb) {
      await flutterLocalNotificationsPlugin
          .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>()
          ?.createNotificationChannel(channel);
    }

    // ✅ استقبال الإشعار أثناء فتح التطبيق

    FirebaseMessaging.onMessage.listen(
      (RemoteMessage message) {
        RemoteNotification? notification = message.notification;

        AndroidNotification? android = message.notification?.android;

        if (!kIsWeb && notification != null && android != null) {
          flutterLocalNotificationsPlugin.show(
            notification.hashCode,
            notification.title,
            notification.body,
            NotificationDetails(
              android: AndroidNotificationDetails(
                channel.id,
                channel.name,
                channelDescription: channel.description,
                importance: Importance.high,
                priority: Priority.high,
              ),
            ),
          );
        }
      },
    );

    debugPrint(
      '✅ Notifications initialized successfully',
    );
  } catch (e) {
    debugPrint(
      '❌ Notifications error: $e',
    );
  }

  runApp(
    const MyApp(),
  );
}

class MyApp extends StatelessWidget {
  const MyApp({
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'MASCAN - إدارة العقارات',
      theme: ThemeData(
        useMaterial3: true,
        primarySwatch: Colors.blue,
        fontFamily: 'Cairo',
        // iOS يبقى على انتقاله الأصلي حتى تعمل إيماءة السحب للرجوع
        pageTransitionsTheme: const PageTransitionsTheme(
          builders: {
            TargetPlatform.android: AppPageTransitionsBuilder(),
            TargetPlatform.windows: AppPageTransitionsBuilder(),
            TargetPlatform.macOS: AppPageTransitionsBuilder(),
            TargetPlatform.linux: AppPageTransitionsBuilder(),
          },
        ),
      ),
      themeMode: ThemeMode.system,
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: const [
        Locale('ar', 'SA'),
      ],
      locale: const Locale(
        'ar',
        'SA',
      ),
      // ✅ تتبع أي لمسة في كامل التطبيق لإعادة ضبط مؤقت الخمول
      builder: (context, child) => Listener(
        behavior: HitTestBehavior.translucent,
        onPointerDown: (_) => ActivityTracker.ping(),
        child: child,
      ),
      home: const AuthChecker(),
      routes: {
        '/notifications': (context) => const NotificationsPage(),
      },
    );
  }
}

class AuthChecker extends StatefulWidget {
  const AuthChecker({
    super.key,
  });

  @override
  State<AuthChecker> createState() => _AuthCheckerState();
}

class _AuthCheckerState extends State<AuthChecker> {
  // ✅ تخزين الـ Futures لكل مستخدم حتى لا يُعاد فحص الجهاز والاشتراك
  // مع كل rebuild (كان يزيد failedAttempts ويحظر الجهاز تلقائياً)
  String? _cachedUid;
  Future<bool>? _deviceFuture;
  Future<bool>? _subscriptionFuture;

  void _prepareFutures(String uid) {
    if (_cachedUid == uid && _deviceFuture != null) return;
    _cachedUid = uid;
    _deviceFuture = DeviceService.checkDeviceApproval();
    _subscriptionFuture = null;
  }

  Future<bool> checkSubscription() async {
    final user = FirebaseAuth.instance.currentUser;

    if (user == null) return false;

    final doc = await FirebaseFirestore.instance
        .collection('users')
        .doc(user.uid)
        .get();

    if (!doc.exists) return false;

    final data = doc.data()!;

    if (data['isBlocked'] == true) {
      return false;
    }

    if (data['subscriptionStatus'] != 'active') {
      return false;
    }

    final end = data['subscriptionEnd'];

    if (end == null) {
      return false;
    }

    final endDate = (end as Timestamp).toDate();

    final active = DateTime.now().isBefore(endDate);

    // الويب يدخل مباشرة؛ على الجوال يُسجَّل بعد شاشة البصمة
    if (active && kIsWeb) DeviceService.recordLogin();

    return active;
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: FirebaseAuth.instance.authStateChanges(),
      builder: (
        context,
        snapshot,
      ) {
        // ⏳ تحميل

        if (snapshot.connectionState == ConnectionState.waiting) {
          return const MascanSplash();
        }

        // ❌ غير مسجل دخول

        if (!snapshot.hasData || snapshot.data == null) {
          _cachedUid = null;
          _deviceFuture = null;
          _subscriptionFuture = null;
          return const LoginPage();
        }

        // ✅ فحص الجهاز

        _prepareFutures(snapshot.data!.uid);

        return FutureBuilder<bool>(
          future: _deviceFuture,
          builder: (
            context,
            deviceSnapshot,
          ) {
            // ⏳ جاري فحص الجهاز

            if (deviceSnapshot.connectionState == ConnectionState.waiting) {
              return const MascanSplash();
            }

            // ⛔ الجهاز غير معتمد

            if (deviceSnapshot.data != true) {
              return const WaitingApprovalPage();
            }

            // ✅ الجهاز معتمد -> فحص الاشتراك

            _subscriptionFuture ??= checkSubscription();

            return FutureBuilder<bool>(
              future: _subscriptionFuture,
              builder: (context, subSnapshot) {
                if (subSnapshot.connectionState == ConnectionState.waiting) {
                  return const MascanSplash();
                }

                // ✅ الاشتراك فعال

                if (subSnapshot.data == true) {
                  if (kIsWeb) {
                    return const HomePage();
                  }

                  return const BiometricPage();
                }

                // ❌ الاشتراك منتهي أو موقوف

                return const LoginPage();
              },
            );
          },
        );
      },
    );
  }
}
