import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'dart:typed_data';
import 'package:hijri/hijri_calendar.dart';

class NotificationService {
  static final NotificationService _instance = NotificationService._internal();

  factory NotificationService() => _instance;

  NotificationService._internal();

  final FlutterLocalNotificationsPlugin flutterLocalNotificationsPlugin =
      FlutterLocalNotificationsPlugin();

  // ✅ تتبع حالة التهيئة
  bool _isInitialized = false;

  // ================== تهيئة الإشعارات ==================

  Future<void> initialize() async {
    // منع التهيئة المزدوجة

    if (_isInitialized) return;

    _isInitialized = true;

    const AndroidInitializationSettings initializationSettingsAndroid =
        AndroidInitializationSettings(
      '@drawable/ic_stat_mascan',
    );

    const DarwinInitializationSettings initializationSettingsIOS =
        DarwinInitializationSettings(
      requestAlertPermission: true,
      requestBadgePermission: true,
      requestSoundPermission: true,
      defaultPresentAlert: true,
      defaultPresentSound: true,
      defaultPresentBadge: true,
    );

    const InitializationSettings initializationSettings =
        InitializationSettings(
      android: initializationSettingsAndroid,
      iOS: initializationSettingsIOS,
    );

    try {
      await flutterLocalNotificationsPlugin.initialize(
        initializationSettings,
      );
    } catch (e) {
      debugPrint(
        'خطأ تهيئة الإشعارات: $e',
      );
    }
  }

  // ================== طلب صلاحيات الإشعارات ==================

  Future<void> requestPermissions() async {
    // WEB لا يدعم flutter_local_notifications

    if (kIsWeb) return;

    try {
      await flutterLocalNotificationsPlugin
          .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>()
          ?.requestNotificationsPermission();
    } catch (e) {
      debugPrint(
        'خطأ صلاحيات الإشعارات: $e',
      );
    }
  }

  // ================== إظهار إشعار ==================

  Future<void> showNotificationWithSound({
    required int id,
    required String title,
    required String body,
  }) async {
    // WEB لا يدعم flutter_local_notifications

    if (kIsWeb) return;

    try {
      final AndroidNotificationDetails androidPlatformChannelSpecifics =
          AndroidNotificationDetails(
        'rent_notifications_channel',
        'إشعارات الإيجار',
        channelDescription: 'تنبيهات مواعيد استحقاق الإيجار',
        importance: Importance.max,
        priority: Priority.high,
        playSound: true,
        sound: const RawResourceAndroidNotificationSound(
          'notification_sound',
        ),
        enableVibration: true,
        vibrationPattern: Int64List.fromList([
          0,
          500,
          1000,
          500,
        ]),
      );

      const DarwinNotificationDetails iOSPlatformChannelSpecifics =
          DarwinNotificationDetails(
        presentAlert: true,
        presentSound: true,
        presentBadge: true,
      );

      final NotificationDetails platformChannelSpecifics = NotificationDetails(
        android: androidPlatformChannelSpecifics,
        iOS: iOSPlatformChannelSpecifics,
      );

      await flutterLocalNotificationsPlugin.show(
        id,
        title,
        body,
        platformChannelSpecifics,
      );
    } catch (e) {
      debugPrint(
        'خطأ إظهار الإشعار: $e',
      );
    }
  }

  // ================== إرسال إشعارات العقود ==================

  Future<void> sendDueDateNotifications(
    List<Map<String, dynamic>> contracts,
  ) async {
    for (int i = 0; i < contracts.length; i++) {
      final contract = contracts[i];

      final daysRemaining = contract['daysRemaining'] as int;

      String title;

      String body;

      if (daysRemaining < 0) {
        title = '⚠️ دفعة متأخرة';

        body = '${contract['tenantName']} - متأخر ${-daysRemaining} أيام';
      } else if (daysRemaining == 0) {
        title = '📅 موعد السداد اليوم';

        body = '${contract['tenantName']} - يجب السداد اليوم';
      } else {
        title = '⏰ تذكير: موعد سداد قريب';

        body = '${contract['tenantName']} - متبقي $daysRemaining أيام';
      }

      await showNotificationWithSound(
        id: i + 1000,
        title: title,
        body: body,
      );

      await Future.delayed(
        const Duration(
          seconds: 1,
        ),
      );
    }
  }

  // ================== إرسال إشعارات بالخلفية ==================

  Future<void> sendBackgroundNotifications() async {
    try {
      final userId = FirebaseAuth.instance.currentUser?.uid;

      if (userId == null || userId.isEmpty) {
        return;
      }

      final contracts = await fetchDueContracts(
        userId,
      );

      if (contracts.isEmpty) {
        return;
      }

      await sendDueDateNotifications(
        contracts,
      );
    } catch (e) {
      debugPrint(
        'خطأ في إرسال الإشعارات الخلفية: $e',
      );
    }
  }

  // ================== جلب العقود المستحقة ==================

  Future<List<Map<String, dynamic>>> fetchDueContracts(
    String userId,
  ) async {
    List<Map<String, dynamic>> dueContracts = [];

    try {
      final contractsSnapshot = await FirebaseFirestore.instance
          .collection(
            'contracts',
          )
          .where(
            'userId',
            isEqualTo: userId,
          )
          .get();

      // ✅ العقود لا تحتوي حقل dueDate مباشر؛ التواريخ داخل installments
      // (سابقاً لم يكن يُرسل أي إشعار، ولو فشل التحويل كان يعتبر الاستحقاق اليوم)
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);

      for (var doc in contractsSnapshot.docs) {
        final data = doc.data();

        final installments = data['installments'];
        if (installments is! List) continue;

        // أقرب قسط غير مدفوع فقط لكل عقد
        DateTime? nearest;
        for (final inst in installments) {
          if (inst is! Map) continue;
          if (inst['isPaid'] == true) continue;

          final due = _parseDueDate(inst['dueDate']?.toString() ?? '');
          if (due == null) continue;

          if (nearest == null || due.isBefore(nearest)) nearest = due;
        }

        if (nearest == null) continue;

        final daysRemaining = nearest.difference(today).inDays;

        if (daysRemaining <= 20) {
          dueContracts.add({
            'tenantName': data['tenantName']?.toString() ?? 'مستأجر',
            'daysRemaining': daysRemaining,
            'type': 'الدفعة المستحقة',
            'apartmentNumber': data['apartmentNumber']?.toString() ?? '',
          });
        }
      }
    } catch (e) {
      debugPrint(
        'خطأ في جلب العقود: $e',
      );
    }

    return dueContracts;
  }

  // ================== تحويل التاريخ (ميلادي yyyy-MM-dd أو هجري dd/MM/yyyy) ==================

  DateTime? _parseDueDate(String value) {
    final s = value.trim();
    if (s.isEmpty) return null;

    try {
      if (s.contains('/')) {
        final p = s.split('/');
        if (p.length != 3) return null;

        final g = HijriCalendar().hijriToGregorian(
          int.parse(p[2]),
          int.parse(p[1]),
          int.parse(p[0]),
        );

        return DateTime(g.year, g.month, g.day);
      }

      final d = DateTime.parse(s);
      return DateTime(d.year, d.month, d.day);
    } catch (_) {
      return null;
    }
  }

  // ================== حذف جميع الإشعارات ==================

  Future<void> cancelAllNotifications() async {
    // WEB لا يدعم flutter_local_notifications

    if (kIsWeb) return;

    try {
      await flutterLocalNotificationsPlugin.cancelAll();
    } catch (e) {
      debugPrint(
        'خطأ إلغاء الإشعارات: $e',
      );
    }
  }
}
