import 'dart:io';
import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:device_info_plus/device_info_plus.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'login_tracker.dart';

class DeviceService {
  static final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  static final FirebaseAuth _auth = FirebaseAuth.instance;

  // ================== تسجيل وقت الدخول ==================

  /// true بعد الدخول بكلمة المرور مباشرة، حتى يُسجَّل نوع الدخول بشكل صحيح
  static bool freshSignIn = false;

  /// يسجل وقت دخول هذا الجهاز ليظهر في لوحة الأدمن (سجل الدخول).
  /// يُستدعى بعد اعتماد الجهاز فقط، ولا يعطّل الدخول إذا فشل.
  static Future<void> recordLogin({bool biometric = false}) async {
    final method =
        freshSignIn ? 'password' : (biometric ? 'biometric' : 'session');
    freshSignIn = false;

    try {
      await LoginTracker.record(
        app: 'mobile',
        method: method,
        deviceId: await getDeviceId(),
        updateTrustedDevice: true,
      );
    } catch (e) {
      debugPrint('recordLogin error: $e');
    }
  }

  // ================== جلب ID الجهاز ==================

  static const String _localIdKey = 'local_device_id';

  /// معرّف عشوائي ثابت يُحفظ محلياً (للويب أو عند فشل قراءة معرف الجهاز)
  static Future<String> _getOrCreateLocalId(String prefix) async {
    final prefs = await SharedPreferences.getInstance();
    var id = prefs.getString(_localIdKey);
    if (id == null || id.isEmpty) {
      final rnd = Random.secure();
      id = '${prefix}_${List.generate(16, (_) => rnd.nextInt(256).toRadixString(16).padLeft(2, '0')).join()}';
      await prefs.setString(_localIdKey, id);
    }
    return id;
  }

  static Future<String> getDeviceId() async {
    // WEB
    // ✅ كان 'WEB_DEVICE' ثابت لكل المتصفحات → أي متصفح في العالم يُعتبر
    // جهازاً معتمداً بمجرد اعتماد متصفح واحد. الآن معرف عشوائي لكل متصفح.
    if (kIsWeb) {
      return _getOrCreateLocalId('web');
    }

    try {
      final deviceInfo = DeviceInfoPlugin();

      if (Platform.isAndroid) {
        final android = await deviceInfo.androidInfo;

        if (android.id.isNotEmpty) return android.id;
      } else if (Platform.isIOS) {
        final ios = await deviceInfo.iosInfo;

        final id = ios.identifierForVendor;
        if (id != null && id.isNotEmpty) return id;
      }
    } catch (e) {
      debugPrint('getDeviceId error: $e');
    }

    // ✅ لا نرجع '' أبداً (doc('') يسبب Exception)
    return _getOrCreateLocalId('dev');
  }

  // ================== جلب اسم الجهاز ==================

  static Future<String> getDeviceName() async {
    // WEB
    if (kIsWeb) {
      return 'Web Browser';
    }

    final deviceInfo = DeviceInfoPlugin();

    if (Platform.isAndroid) {
      final android = await deviceInfo.androidInfo;

      return '${android.brand} ${android.model}';
    } else if (Platform.isIOS) {
      final ios = await deviceInfo.iosInfo;

      return ios.name;
    }

    return 'Unknown Device';
  }

  // ================== فحص موافقة الجهاز ==================

  // ✅ منع الفحص المتزامن المكرر (صفحة الدخول + AuthChecker بنفس اللحظة)
  // كان يسبب زيادة failedAttempts مرتين وإنشاء طلبات موافقة مكررة
  static String? _lastUid;
  static Future<bool>? _lastCheck;
  static DateTime? _lastCheckAt;

  static Future<bool> checkDeviceApproval() {
    final uid = _auth.currentUser?.uid;

    if (uid == null) return Future.value(false);

    final now = DateTime.now();
    if (_lastCheck != null &&
        _lastUid == uid &&
        _lastCheckAt != null &&
        now.difference(_lastCheckAt!) < const Duration(seconds: 10)) {
      return _lastCheck!;
    }

    _lastUid = uid;
    _lastCheckAt = now;
    _lastCheck = _checkDeviceApprovalImpl(uid);
    return _lastCheck!;
  }

  static Future<bool> _checkDeviceApprovalImpl(String uid) async {

    final deviceId = await getDeviceId();

    final devicesCollection =
        _firestore.collection('users').doc(uid).collection('trusted_devices');

    final doc = await devicesCollection.doc(deviceId).get();

    // ================== الجهاز موجود مسبقاً ==================

    if (doc.exists) {
      final data = doc.data();

      if (data == null) {
        await _auth.signOut();

        return false;
      }

      // ================== الجهاز محظور ==================

      if (data['blocked'] == true) {
        await _auth.signOut();

        return false;
      }

      // ================== الجهاز غير موافق عليه ==================

      if (data['approved'] != true) {
        // زيادة عدد المحاولات

        await devicesCollection.doc(deviceId).update({
          'failedAttempts': FieldValue.increment(1),
        });

        final updatedDoc = await devicesCollection.doc(deviceId).get();

        final attempts = updatedDoc.data()?['failedAttempts'] ?? 0;

        // حظر تلقائي بعد 5 محاولات

        if (attempts >= 5) {
          await devicesCollection.doc(deviceId).update({
            'blocked': true,
          });

          await _auth.signOut();
        }

        // ينتظر الموافقة
        return false;
      }

      // ================== تحديث آخر دخول ==================

      await devicesCollection.doc(deviceId).update({
        'lastLogin': FieldValue.serverTimestamp(),
        'failedAttempts': 0,
      });

      return true;
    }

    // ================== أول جهاز بالحساب ==================

    final allDevices = await devicesCollection.get();

    final isFirstDevice = allDevices.docs.isEmpty;

    final deviceName = await getDeviceName();

    // ================== أول جهاز = أساسي ==================

    if (isFirstDevice) {
      await devicesCollection.doc(deviceId).set({
        'deviceId': deviceId,

        'deviceName': deviceName,

        // الإيميل

        'email': _auth.currentUser?.email ?? '',

        // موافقة تلقائية

        'approved': true,

        // الجهاز الأساسي

        'isPrimary': true,

        // إدارة الأجهزة

        'canApproveDevices': true,

        // غير محظور

        'blocked': false,

        // عداد المحاولات

        'failedAttempts': 0,

        // نوع النظام

        'platform': kIsWeb ? 'web' : Platform.operatingSystem,

        // تواريخ

        'createdAt': FieldValue.serverTimestamp(),

        'approvedAt': FieldValue.serverTimestamp(),

        'lastLogin': FieldValue.serverTimestamp(),
      });

      return true;
    }

    // ================== جهاز إضافي يحتاج موافقة ==================

    await devicesCollection.doc(deviceId).set({
      'deviceId': deviceId,

      'deviceName': deviceName,

      // الإيميل

      'email': _auth.currentUser?.email ?? '',

      // غير معتمد

      'approved': false,

      // ليس أساسي

      'isPrimary': false,

      // لا يملك صلاحيات

      'canApproveDevices': false,

      // غير محظور

      'blocked': false,

      // عداد المحاولات

      'failedAttempts': 1,

      // نوع النظام

      'platform': kIsWeb ? 'web' : Platform.operatingSystem,

      // تواريخ

      'createdAt': FieldValue.serverTimestamp(),

      'lastLogin': FieldValue.serverTimestamp(),
    });

    // ================== إنشاء طلب موافقة ==================

    await _firestore
        .collection('users')
        .doc(uid)
        .collection('device_requests')
        .add({
      'deviceId': deviceId,

      'deviceName': deviceName,

      // الإيميل

      'email': _auth.currentUser?.email ?? '',

      'platform': kIsWeb ? 'web' : Platform.operatingSystem,

      'status': 'pending',

      'createdAt': FieldValue.serverTimestamp(),
    });

    // الجهاز يبقى بصفحة الانتظار

    return false;
  }

  // ================== تعيين جهاز كأساسي ==================

  static Future<void> setPrimaryDevice(
    String newPrimaryDeviceId,
  ) async {
    final uid = _auth.currentUser?.uid;

    if (uid == null) return;

    final devicesCollection =
        _firestore.collection('users').doc(uid).collection('trusted_devices');

    final devices = await devicesCollection.get();

    // إزالة الأساسية من الجميع

    for (var doc in devices.docs) {
      await doc.reference.update({
        'isPrimary': false,
        'canApproveDevices': false,
      });
    }

    // تعيين الجهاز الجديد كأساسي

    await devicesCollection.doc(newPrimaryDeviceId).update({
      'isPrimary': true,
      'approved': true,
      'blocked': false,
      'canApproveDevices': true,
      'failedAttempts': 0,
      'approvedAt': FieldValue.serverTimestamp(),
      'lastLogin': FieldValue.serverTimestamp(),
    });
  }

  // ================== حذف جهاز ==================
  static Future<void> removeDevice(
    String deviceId,
  ) async {
    final uid = _auth.currentUser?.uid;

    if (uid == null) return;

    final userRef = _firestore.collection('users').doc(uid);

    final deviceRef = userRef.collection('trusted_devices').doc(deviceId);

    final doc = await deviceRef.get();

    if (!doc.exists) return;

    final data = doc.data();

    if (data == null) return;

    // منع حذف الجهاز الأساسي
    if (data['isPrimary'] == true) {
      throw Exception(
        'لا يمكن حذف الجهاز الأساسي',
      );
    }

    // حذف الجهاز
    await deviceRef.delete();

    // حذف التوكنات المرتبطة بالجهاز
    final tokenDocs = await userRef
        .collection('tokens')
        .where('deviceId', isEqualTo: deviceId)
        .get();

    for (final tokenDoc in tokenDocs.docs) {
      await tokenDoc.reference.delete();
    }
  }

  // ================== حظر جهاز ==================

  static Future<void> blockDevice(
    String deviceId,
  ) async {
    final uid = _auth.currentUser?.uid;

    if (uid == null) return;

    await _firestore
        .collection('users')
        .doc(uid)
        .collection('trusted_devices')
        .doc(deviceId)
        .update({
      'blocked': true,
    });
  }

  // ================== إلغاء حظر جهاز ==================

  static Future<void> unblockDevice(
    String deviceId,
  ) async {
    final uid = _auth.currentUser?.uid;

    if (uid == null) return;

    await _firestore
        .collection('users')
        .doc(uid)
        .collection('trusted_devices')
        .doc(deviceId)
        .update({
      'blocked': false,
      'approved': true,
    });
  }
}
