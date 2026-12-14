import 'package:flutter/foundation.dart';

/// ✅ يتتبع أي لمسة في التطبيق كله (وليس الصفحة الرئيسية فقط)
/// حتى لا يتم تسجيل الخروج بسبب الخمول والمستخدم يعمل داخل صفحة أخرى.
class ActivityTracker {
  ActivityTracker._();

  static final ValueNotifier<int> activity = ValueNotifier<int>(0);

  static void ping() => activity.value++;
}
