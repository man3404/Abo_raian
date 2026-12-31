import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:device_info_plus/device_info_plus.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// يسجل وقت دخول أي جهاز في Firestore:
///
///   users/{uid}/login_logs/{auto}      ← سجل كامل: الوقت، الجهاز، النظام، المصدر، الطريقة
///   users/{uid}/trusted_devices/{id}   ← lastLoginAt + loginCount (للأجهزة الموثقة فقط)
///   users/{uid}                        ← lastLogin + lastLoginDevice + lastLoginPlatform
///
/// نفس الملف يعمل في لوحة الإدارة وفي تطبيق Livora، على كل الأنظمة
/// (أندرويد، آيفون، ويب، ويندوز، ماك).
///
/// لا يرمي أخطاء أبدًا ولا يعطّل الدخول — كل كتابة مستقلة عن الأخرى.
class LoginTracker {
  LoginTracker._();

  static const _prefsKey = 'login_tracker_device_id';

  static String? _cachedId;
  static String? _cachedName;
  static String? _lastKey;
  static DateTime? _lastAt;

  /// android / ios / web / windows / macos / linux
  static String get platform =>
      kIsWeb ? 'web' : defaultTargetPlatform.name.toLowerCase();

  /// [app]: 'admin' للوحة الإدارة، 'mobile' لتطبيق Livora
  /// [method]: 'password' | 'otp' | 'biometric' | 'session'
  /// [deviceId]: في تطبيق Livora مرّر نفس معرّف مستند trusted_devices
  ///             حتى يتحدث "آخر دخول" للجهاز الموثق. إن لم يُمرَّر يُنشأ معرّف ثابت للجهاز.
  /// [updateTrustedDevice]: true في تطبيق Livora فقط. يحدّث الجهاز إن كان موثقًا،
  ///                        ولا ينشئ جهازًا جديدًا أبدًا (حتى لا يتجاوز التوثيق).
  static Future<void> record({
    required String app,
    required String method,
    String? deviceId,
    String? deviceName,
    bool updateTrustedDevice = false,
  }) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    // منع التكرار إذا استُدعي مرتين بنفس اللحظة
    final key = '${user.uid}|$app';
    final now = DateTime.now();
    if (_lastKey == key &&
        _lastAt != null &&
        now.difference(_lastAt!) < const Duration(seconds: 30)) {
      return;
    }
    _lastKey = key;
    _lastAt = now;

    try {
      final id = deviceId ?? await _deviceId();
      final name = deviceName ?? await _deviceName();
      final userRef =
          FirebaseFirestore.instance.collection('users').doc(user.uid);

      await Future.wait([
        _safe(() => userRef.collection('login_logs').add({
              'uid': user.uid,
              'email': user.email,
              'deviceId': id,
              'deviceName': name,
              'platform': platform,
              'app': app,
              'method': method,
              'at': FieldValue.serverTimestamp(),
            })),
        if (updateTrustedDevice)
          // update وليس set: إذا الجهاز غير موثق تفشل بهدوء ولا يُنشأ
          _safe(() => userRef.collection('trusted_devices').doc(id).update({
                'lastLoginAt': FieldValue.serverTimestamp(),
                'lastLoginMethod': method,
                'loginCount': FieldValue.increment(1),
              })),
        _safe(() => userRef.update({
              'lastLogin': FieldValue.serverTimestamp(),
              'lastLoginDevice': name,
              'lastLoginPlatform': platform,
            })),
      ]);
    } catch (e) {
      debugPrint('LoginTracker: $e');
    }
  }

  static Future<void> _safe(Future<void> Function() run) async {
    try {
      await run();
    } catch (e) {
      debugPrint('LoginTracker: $e');
    }
  }

  // ------------------------------------------------------------ هوية الجهاز

  /// معرّف ثابت لكل جهاز/متصفح (يُحفظ محليًا)
  static Future<String> _deviceId() async {
    final cached = _cachedId;
    if (cached != null) return cached;
    var id = '${platform}_${_random(16)}';
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getString(_prefsKey);
      if (saved != null && saved.isNotEmpty) {
        id = saved;
      } else {
        await prefs.setString(_prefsKey, id);
      }
    } catch (_) {}
    _cachedId = id;
    return id;
  }

  static String _random(int length) {
    const chars = 'abcdefghijklmnopqrstuvwxyz0123456789';
    final r = Random.secure();
    return List.generate(length, (_) => chars[r.nextInt(chars.length)]).join();
  }

  /// اسم مقروء: "Samsung SM-S918B" / "Chrome • Windows" / "iPhone (iPhone15,2)"
  static Future<String> _deviceName() async {
    final cached = _cachedName;
    if (cached != null) return cached;
    var name = '';
    try {
      final info = DeviceInfoPlugin();
      if (kIsWeb) {
        final w = await info.webBrowserInfo;
        name = _join([_browser(w.browserName.name), _webOs(_s(w.platform))]);
      } else if (defaultTargetPlatform == TargetPlatform.android) {
        final a = await info.androidInfo;
        name = '${_cap(_s(a.brand))} ${_s(a.model)}'.trim();
      } else if (defaultTargetPlatform == TargetPlatform.iOS) {
        final i = await info.iosInfo;
        final machine = _s(i.utsname.machine);
        name = machine.isEmpty ? _s(i.name) : '${_s(i.name)} ($machine)';
      } else if (defaultTargetPlatform == TargetPlatform.windows) {
        final w = await info.windowsInfo;
        name = _join([_s(w.computerName), _s(w.productName)]);
      } else if (defaultTargetPlatform == TargetPlatform.macOS) {
        final m = await info.macOsInfo;
        name = _join([_s(m.computerName), _s(m.model)]);
      } else if (defaultTargetPlatform == TargetPlatform.linux) {
        final l = await info.linuxInfo;
        name = _s(l.prettyName);
      }
    } catch (_) {}
    if (name.trim().isEmpty) name = platform;
    _cachedName = name;
    return name;
  }

  static String _s(Object? v) => v?.toString().trim() ?? '';

  static String _cap(String s) =>
      s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);

  static String _join(List<String> parts) =>
      parts.where((p) => p.isNotEmpty).join(' • ');

  static String _browser(String n) {
    switch (n) {
      case 'chrome':
        return 'Chrome';
      case 'safari':
        return 'Safari';
      case 'firefox':
        return 'Firefox';
      case 'edge':
        return 'Edge';
      case 'opera':
        return 'Opera';
      case 'samsungInternet':
        return 'Samsung Internet';
      case 'msie':
        return 'Internet Explorer';
      default:
        return 'متصفح';
    }
  }

  static String _webOs(String p) {
    final s = p.toLowerCase();
    if (s.contains('win')) return 'Windows';
    if (s.contains('iphone')) return 'iPhone';
    if (s.contains('ipad')) return 'iPad';
    if (s.contains('mac')) return 'Mac';
    if (s.contains('android') || s.contains('arm') || s.contains('aarch')) {
      return 'Android';
    }
    if (s.contains('linux')) return 'Linux';
    return p;
  }
}
