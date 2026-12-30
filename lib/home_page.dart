// ignore_for_file: unused_field
import 'package:app_apple/services/device_service.dart';

import 'login_page.dart';
import 'dart:async';
import 'contracts_excel_export_page.dart';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'dashboard_page.dart';
import 'due_payments_page.dart';
import 'package:flutter/foundation.dart';
import 'add_property_page.dart';
import 'edit_property_page.dart';
import 'property_detail_page.dart';
import 'notifications_page.dart';
import 'notification_service.dart';
import 'owners_page.dart';
import 'tenants_archive_page.dart';
import 'package:flutter/services.dart';
import 'tenants_list_page.dart';
import 'device_requests_page.dart';
import 'package:hijri/hijri_calendar.dart';
import 'biometric_page.dart';
import 'services/activity_tracker.dart';
import 'widgets/app_motion.dart';
import 'widgets/mascan_logo.dart';
import 'package:url_launcher/url_launcher.dart';

// ─────────────────────────────────────────────
//  ألوان الثيم الأبيض والذهبي
// ─────────────────────────────────────────────
class _AppColors {
  // ذهبي
  static const goldPrimary = Color(0xFFCB9F2B);
  static const goldDark = Color(0xFF8A6A10);
  static const goldText = Color(0xFF7A5500); // نص فوق خلفية ذهبية
  static const goldAccent = Color(0xFFD4AF37); // ذهبي للأسعار

  // AppBar نيلي داكن
  static const navyDark = Color(0xFF1A2744); // خلفية AppBar

  // خلفيات
  static const whiteBg = Color(0xFFF2EFE8); // خلفية كريمية دافئة
  static const whiteCard = Color(0xFFFFFFFF); // بطاقات
  static const surfaceGray = Color(0xFFF0F0F0); // حقول / أسطح داخلية

  // حدود
  static const borderGray = Color(0xFFE0E0E0);

  // نصوص
  static const textDark = Color(0xFF111111); // عناوين رئيسية
  static const textBody = Color(0xFF444444); // نص عادي
  static const textSub = Color(0xFF777777); // ثانوي
  static const textHint = Color(0xFF999999); // hint

  // شريط سفلي
  static const navBg = Color(0xFF1A2744); // شريط سفلي داكن
}

// ─────────────────────────────────────────────
//  Responsive helper
// ─────────────────────────────────────────────
class Responsive {
  static double width(BuildContext context, {double factor = 1.0}) =>
      MediaQuery.of(context).size.width * factor;
  static double height(BuildContext context, {double factor = 1.0}) =>
      MediaQuery.of(context).size.height * factor;
  static double fontSize(BuildContext context, double size) {
    double scale = MediaQuery.of(context).textScaleFactor.clamp(0.8, 1.3);
    return size * scale;
  }

  static double padding(BuildContext context,
          {double small = 12, double medium = 18, double large = 24}) =>
      MediaQuery.of(context).size.width < 600
          ? small
          : MediaQuery.of(context).size.width < 900
              ? medium
              : large;
  static double iconSize(BuildContext context,
          {double small = 24, double medium = 32, double large = 40}) =>
      MediaQuery.of(context).size.width < 600
          ? small
          : MediaQuery.of(context).size.width < 900
              ? medium
              : large;
  static bool isTablet(BuildContext context) =>
      MediaQuery.of(context).size.width >= 600;
  static bool isMobile(BuildContext context) =>
      MediaQuery.of(context).size.width < 600;
  static bool isDesktop(BuildContext context) =>
      MediaQuery.of(context).size.width >= 1100;
}

// ─────────────────────────────────────────────
//  HomePage
// ─────────────────────────────────────────────
class HomePage extends StatefulWidget {
  const HomePage({super.key});
  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage>
    with WidgetsBindingObserver, SingleTickerProviderStateMixin {
  String get _userId => FirebaseAuth.instance.currentUser?.uid ?? '';
  String _userName = 'مستخدم';
  final NotificationService _notificationService = NotificationService();
  final TextEditingController _searchController = TextEditingController();

  Timer? _idleTimer;
  Timer? _bgTimer;

  // اشتراكات تُلغى عند الخروج من الصفحة
  StreamSubscription<String>? _tokenSub;
  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? _blockedSub;

  static const Duration idleTimeout = Duration(minutes: 15);
  static const Duration backgroundTimeout = Duration(minutes: 5);

  late AnimationController _pulseController;
  late Animation<double> _pulseAnimation;

  void _resetIdleTimer() {
    _idleTimer?.cancel();
    _idleTimer = Timer(idleTimeout, () => _autoLogout(reason: 'idle'));
  }

  Future<void> _autoLogout({String reason = 'idle'}) async {
    if (!mounted) return;

    _idleTimer?.cancel();
    _bgTimer?.cancel();

    await _notificationService.cancelAllNotifications();

    if (kIsWeb) {
      await FirebaseAuth.instance.signOut();

      if (!mounted) return;

      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(
          builder: (_) => const LoginPage(),
        ),
        (route) => false,
      );
    } else {
      // ✅ قفل التطبيق بالبصمة بدل exit(0)
      // (exit مرفوض في App Store ويُعتبر Crash في iOS)
      if (!mounted) return;

      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(
          builder: (_) => const BiometricPage(),
        ),
        (route) => false,
      );
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    super.didChangeAppLifecycleState(state);
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive) {
      _idleTimer?.cancel();
      _bgTimer?.cancel();
      _bgTimer =
          Timer(backgroundTimeout, () => _autoLogout(reason: 'background'));
    }
    if (state == AppLifecycleState.resumed) {
      _bgTimer?.cancel();
      _bgTimer = null;
      _resetIdleTimer();
    }
    if (state == AppLifecycleState.detached) {
      _autoLogout(reason: 'background');
    }
  }

  Future<void> _loadUserName() async {
    final user = FirebaseAuth.instance.currentUser;

    if (user == null) return;

    final doc = await FirebaseFirestore.instance
        .collection('users')
        .doc(user.uid)
        .get();

    if (!doc.exists) return;

    final data = doc.data();

    if (data == null || !mounted) return;

    setState(() {
      _userName = data['name'] ?? 'مستخدم';
    });
  }

  @override
  void initState() {
    super.initState();

    _loadUserName();

    WidgetsBinding.instance.addObserver(this);
    ActivityTracker.activity.addListener(_resetIdleTimer);
    _resetIdleTimer();
    checkBlockedUser();
    _saveToken();
    _listenToTokenRefresh();

    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2500),
    )..repeat(reverse: true);

    _pulseAnimation = Tween<double>(
      begin: 0.88,
      end: 1.0,
    ).animate(
      CurvedAnimation(
        parent: _pulseController,
        curve: Curves.easeInOut,
      ),
    );
  }

  @override
  void dispose() {
    _idleTimer?.cancel();
    _bgTimer?.cancel();
    _tokenSub?.cancel();
    _blockedSub?.cancel();
    ActivityTracker.activity.removeListener(_resetIdleTimer);
    _searchController.dispose();
    _pulseController.dispose();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  DateTime? parseDate(String dateStr) {
    try {
      if (dateStr.contains('/') &&
          dateStr.split('/').last.length == 4 &&
          int.tryParse(dateStr.split('/').last) != null &&
          int.parse(dateStr.split('/').last) < 1700) {
        final parts = dateStr.split('/');

        if (parts.length != 3) return null;

        final hijri = HijriCalendar()
          ..hDay = int.parse(parts[0])
          ..hMonth = int.parse(parts[1])
          ..hYear = int.parse(parts[2]);

        final g = hijri.hijriToGregorian(
          hijri.hYear,
          hijri.hMonth,
          hijri.hDay,
        );

        return DateTime(
          g.year,
          g.month,
          g.day,
        );
      }

      return DateTime.parse(dateStr);
    } catch (_) {
      return null;
    }
  }

  Future<void> _saveToken() async {
    try {
      await FirebaseMessaging.instance.requestPermission();
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) return;
      String? token;
      if (kIsWeb) {
        token = await FirebaseMessaging.instance.getToken(
          vapidKey:
              'BHyp04MliBQmSU-05H7hRx0Xz7eeD7pHrjOUCnGao0uwyBrbsxVsaavmO-t6eI_FGJz_MO-ebRbhaMLCj9TW1jQ',
        );
      } else {
        token = await FirebaseMessaging.instance.getToken();
      }
      if (token == null) return;
      String deviceName = "Web Browser";
      String deviceId = "web";
      try {
        // ✅ يعمل على Android و iOS و Web (androidInfo كان يفشل على iOS)
        deviceName = await DeviceService.getDeviceName();
        deviceId = await DeviceService.getDeviceId();
      } catch (e) {
        debugPrint("Device info error: $e");
      }
      await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .collection('tokens')
          .doc(token)
          .set({
        'token': token,
        'deviceId': deviceId,
        'deviceName': deviceName,
        'email': user.email ?? '',
        'name': user.displayName ?? 'مستخدم',
        'createdAt': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      debugPrint("Save Token Error: $e");
    }
  }

  void _listenToTokenRefresh() {
    _tokenSub?.cancel();
    _tokenSub =
        FirebaseMessaging.instance.onTokenRefresh.listen((newToken) async {
      try {
        final user = FirebaseAuth.instance.currentUser;
        if (user == null) return;
        String deviceName = "Unknown Device";
        String deviceId = "unknown";
        deviceName = await DeviceService.getDeviceName();
        deviceId = await DeviceService.getDeviceId();
        await FirebaseFirestore.instance
            .collection('users')
            .doc(user.uid)
            .collection('tokens')
            .doc(newToken)
            .set({
          'token': newToken,
          'deviceId': deviceId,
          'deviceName': deviceName,
          'email': user.email ?? '',
          'name': user.displayName ?? 'مستخدم',
          'updatedAt': FieldValue.serverTimestamp(),
        });
      } catch (e) {
        debugPrint(e.toString());
      }
    });
  }

  void checkBlockedUser() {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;
    _blockedSub?.cancel();
    _blockedSub = FirebaseFirestore.instance
        .collection('users')
        .doc(user.uid)
        .snapshots()
        .listen((doc) async {
      final data = doc.data();
      if (data == null) return;
      if (data['isBlocked'] == true) {
        await FirebaseAuth.instance.signOut();
        if (!mounted) return;
        SystemNavigator.pop();
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تم حظر حسابك')),
        );
      }
    });
  }

  Future<void> _logout() async {
    _idleTimer?.cancel();
    _bgTimer?.cancel();

    await _notificationService.cancelAllNotifications();

    // ✅ حذف توكن هذا الجهاز حتى لا تصله إشعارات حساب خرج منه
    try {
      final uid = _userId;
      final token = await FirebaseMessaging.instance.getToken(
        vapidKey: kIsWeb
            ? 'BHyp04MliBQmSU-05H7hRx0Xz7eeD7pHrjOUCnGao0uwyBrbsxVsaavmO-t6eI_FGJz_MO-ebRbhaMLCj9TW1jQ'
            : null,
      );
      if (uid.isNotEmpty && token != null) {
        await FirebaseFirestore.instance
            .collection('users')
            .doc(uid)
            .collection('tokens')
            .doc(token)
            .delete();
      }
    } catch (e) {
      debugPrint('Token delete error: $e');
    }

    // ✅ تسجيل خروج فعلي على جميع المنصات
    // (سابقاً على الجوال كان exit(0) فقط والحساب يبقى مسجلاً)
    await FirebaseAuth.instance.signOut();

    if (!mounted) return;

    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(
        builder: (_) => const LoginPage(),
      ),
      (route) => false,
    );
  }

  // ignore: unused_element
  Future<void> _deleteProperty(String docId, String propertyName) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: _AppColors.whiteCard,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: const Text("تأكيد الحذف",
            style: TextStyle(
                color: _AppColors.textDark, fontWeight: FontWeight.bold)),
        content: Text('هل تريد حذف عقار "$propertyName" ؟',
            style: const TextStyle(color: _AppColors.textBody)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text("إلغاء",
                style: TextStyle(
                    color: _AppColors.goldPrimary,
                    fontWeight: FontWeight.w700)),
          ),
          _dialogActionButton(
            label: "حذف",
            color: Colors.red.shade700,
            onTap: () => Navigator.pop(context, true),
          ),
        ],
      ),
    );
    if (confirm != true) return;
    try {
      // ✅ استعلامين فقط بدل N+1، مقيدة بالمستخدم الحالي، وحذف دفعة واحدة
      final db = FirebaseFirestore.instance;
      final apartments = await db
          .collection('apartments')
          .where('propertyId', isEqualTo: docId)
          .where('userId', isEqualTo: _userId)
          .get();
      final contracts = await db
          .collection('contracts')
          .where('propertyId', isEqualTo: docId)
          .where('userId', isEqualTo: _userId)
          .get();

      // عقود قديمة قد لا تحتوي propertyId → نجلبها أيضاً عبر apartmentId
      final aptIds = apartments.docs.map((d) => d.id).toList();
      final extraContracts = <DocumentReference>[];
      for (var i = 0; i < aptIds.length; i += 30) {
        final chunk = aptIds.sublist(i, (i + 30).clamp(0, aptIds.length));
        final snap = await db
            .collection('contracts')
            .where('apartmentId', whereIn: chunk)
            .where('userId', isEqualTo: _userId)
            .get();
        extraContracts.addAll(snap.docs.map((d) => d.reference));
      }

      final refs = <DocumentReference>{
        ...contracts.docs.map((d) => d.reference),
        ...extraContracts,
        ...apartments.docs.map((d) => d.reference),
        db.collection('properties').doc(docId),
      }.toList();

      // حد الـ batch في Firestore هو 500 عملية
      for (var i = 0; i < refs.length; i += 450) {
        final batch = db.batch();
        for (final ref in refs.skip(i).take(450)) {
          batch.delete(ref);
        }
        await batch.commit();
      }
      if (mounted) _showSnack("تم حذف العقار بنجاح", Colors.orange.shade700);
    } catch (e) {
      if (mounted) _showSnack("$e", Colors.red.shade700);
    }
  }

  // ignore: unused_element
  void _showSnack(String msg, Color color) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg,
            style: const TextStyle(
                color: Colors.white, fontWeight: FontWeight.w600)),
        backgroundColor: color,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        margin: const EdgeInsets.all(16),
      ),
    );
  }

  // ─────────────────────────────────────────────
  //  فتح رابط الفواتير
  //  الويب: تبويب جديد في المتصفح
  //  الجوال: متصفح داخل التطبيق (Safari View / Custom Tabs)
  // ─────────────────────────────────────────────
  static const String _billsUrl = 'https://abokareem.com/foateer/index.php';

  Future<void> _openBillsLink() async {
    final uri = Uri.parse(_billsUrl);
    try {
      final ok = await launchUrl(
        uri,
        mode: kIsWeb ? LaunchMode.platformDefault : LaunchMode.inAppBrowserView,
        webOnlyWindowName: '_blank',
      );
      if (!ok && mounted) {
        _showSnack('تعذّر فتح الرابط', Colors.red.shade700);
      }
    } catch (e) {
      debugPrint('Open bills link error: $e');
      if (mounted) _showSnack('تعذّر فتح الرابط', Colors.red.shade700);
    }
  }

  Stream<int> _getNotificationsCount() {
    return FirebaseFirestore.instance
        .collection('contracts')
        .where('userId', isEqualTo: _userId)
        .snapshots()
        .map((snapshot) {
      int count = 0;
      final now = DateTime.now();
      for (var doc in snapshot.docs) {
        final data = doc.data();
        final installments = data['installments'];
        if (installments is List) {
          for (var inst in installments) {
            if (inst is Map) {
              final isPaid = inst['isPaid'] == true;
              final dueDate = inst['dueDate'];

              if (!isPaid && dueDate != null && dueDate.toString().isNotEmpty) {
                try {
                  final dt = parseDate(dueDate.toString());

                  if (dt == null) continue;

                  final daysLeft = dt.difference(now).inDays;

                  if (!dt.isAfter(now) || (daysLeft <= 10 && daysLeft >= 0)) {
                    count++;
                  }
                } catch (_) {}
              }
            }
          }
        }
      }
      return count;
    });
  }

  // ─────────────────────────────────────────────
  //  بطاقة العقار – قابلة للضغط بالكامل
  //  شريط حالة ← صورة + اسم + حي + مالك + حالة ← إحصائيات ← إشغال ← أزرار
  // ─────────────────────────────────────────────
  void _go(Widget page) =>
      Navigator.push(context, MaterialPageRoute(builder: (_) => page));

  Widget buildPropertyCard({
    required String propertyId,
    required String propertyName,
    required String district,
    required String owner,
    required String phone,
    required Map<String, dynamic> data,
  }) {
    final String imageUrl = (data['imageUrl'] ?? '').toString();
    final ownerName = (data['ownerName'] ?? owner).toString().trim();

    void openDetails() => _go(PropertyDetailPage(
          propertyId: propertyId,
          data: data,
          propertyName: propertyName,
        ));

    return Directionality(
      textDirection: TextDirection.rtl,
      child: StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance
            .collection('apartments')
            .where('propertyId', isEqualTo: propertyId)
            .snapshots(),
        builder: (context, aptSnap) {
          final aptDocs = aptSnap.data?.docs ?? [];
          final totalUnits = aptDocs.length;

          return StreamBuilder<QuerySnapshot>(
            stream: FirebaseFirestore.instance
                .collection('contracts')
                .where('propertyId', isEqualTo: propertyId)
                .where('userId', isEqualTo: _userId)
                .snapshots(),
            builder: (context, contractSnap) {
              final contractDocs = contractSnap.data?.docs ?? [];
              final vacantUnits =
                  (totalUnits - contractDocs.length).clamp(0, totalUnits);
              final rentedUnits = totalUnits - vacantUnits;
              int overdueCount = 0;
              bool hasDueSoon = false;
              final now = DateTime.now();

              for (var doc in contractDocs) {
                final d = doc.data() as Map<String, dynamic>;
                final installments = d['installments'];
                if (installments is List) {
                  for (var inst in installments) {
                    if (inst is! Map || inst['isPaid'] == true) continue;
                    final dueDate = inst['dueDate'];
                    if (dueDate == null || dueDate.toString().isEmpty) {
                      continue;
                    }
                    final dt = parseDate(dueDate.toString());
                    if (dt == null) continue;
                    if (dt.isBefore(now)) {
                      overdueCount++;
                    } else if (dt.difference(now).inDays <= 7) {
                      hasDueSoon = true;
                    }
                  }
                }
              }

              // ── حالة العقار: لون الكارت كامل ──
              late final Color accent;
              late final String statusText;
              late final IconData statusIcon;
              if (overdueCount > 0) {
                accent = const Color(0xFFDC2626);
                statusText = overdueCount == 1
                    ? 'دفعة متأخرة'
                    : '$overdueCount دفعات متأخرة';
                statusIcon = Icons.error_rounded;
              } else if (hasDueSoon) {
                accent = const Color(0xFFCA8A04);
                statusText = 'دفعة مستحقة قريباً';
                statusIcon = Icons.schedule_rounded;
              } else if (contractDocs.isNotEmpty) {
                accent = const Color(0xFF16A34A);
                statusText = 'جميع الدفعات مسددة';
                statusIcon = Icons.check_circle_rounded;
              } else {
                accent = _AppColors.textSub;
                statusText = 'لا توجد عقود';
                statusIcon = Icons.info_outline_rounded;
              }
              final neutral = contractDocs.isEmpty && overdueCount == 0;
              final occupancy =
                  totalUnits == 0 ? 0.0 : rentedUnits / totalUnits;

              return _raised(
                margin: const EdgeInsets.only(bottom: 16),
                edge: neutral
                    ? const Color(0xFFC9C9C9)
                    : Color.alphaBlend(
                        accent.withOpacity(0.60), _AppColors.whiteCard),
                child: Container(
                  decoration: BoxDecoration(
                    // الكرت بلونه الطبيعي، والحالة تظهر في الإطار فقط
                    color: _AppColors.whiteCard,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(
                      color: neutral
                          ? const Color(0xFFD6D6D6)
                          : accent.withOpacity(0.55),
                      width: 1.6,
                    ),
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(18),
                    child: Material(
                      color: Colors.transparent,
                      child: InkWell(
                        onTap: openDetails,
                        splashColor: _AppColors.goldPrimary.withOpacity(0.10),
                        highlightColor:
                            _AppColors.goldPrimary.withOpacity(0.05),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Container(height: 4, color: accent),
                            Padding(
                              padding: const EdgeInsets.all(14),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  // ── الرأس ──
                                  Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Builder(builder: (context) {
                                        final imgSize =
                                            Responsive.isMobile(context)
                                                ? 76.0
                                                : 88.0;
                                        return ClipRRect(
                                          borderRadius:
                                              BorderRadius.circular(14),
                                          child: imageUrl.isNotEmpty
                                              ? Image.network(
                                                  imageUrl,
                                                  width: imgSize,
                                                  height: imgSize,
                                                  fit: BoxFit.cover,
                                                  errorBuilder: (_, __, ___) =>
                                                      _placeholderImage(
                                                          imgSize),
                                                )
                                              : _placeholderImage(imgSize),
                                        );
                                      }),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              propertyName.isNotEmpty
                                                  ? propertyName
                                                  : 'عقار',
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: const TextStyle(
                                                color: _AppColors.textDark,
                                                fontSize: 17,
                                                fontWeight: FontWeight.w800,
                                              ),
                                            ),
                                            if (district.isNotEmpty) ...[
                                              const SizedBox(height: 3),
                                              _iconLine(
                                                  Icons.location_on_outlined,
                                                  district),
                                            ],
                                            if (ownerName.isNotEmpty) ...[
                                              const SizedBox(height: 2),
                                              _iconLine(
                                                  Icons.person_outline_rounded,
                                                  ownerName),
                                            ],
                                            const SizedBox(height: 8),
                                            _propStatusPill(
                                                statusText, statusIcon, accent),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),

                                  // ── الإحصائيات ──
                                  const SizedBox(height: 14),
                                  Row(
                                    children: [
                                      Expanded(
                                        child: _propStat(
                                            Icons.apartment_rounded,
                                            '$totalUnits',
                                            'الوحدات',
                                            _AppColors.textDark),
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: _propStat(
                                            Icons.people_alt_rounded,
                                            '$rentedUnits',
                                            'مؤجرة',
                                            const Color(0xFF16A34A)),
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: _propStat(
                                            Icons.door_front_door_rounded,
                                            '$vacantUnits',
                                            'شاغرة',
                                            vacantUnits > 0
                                                ? const Color(0xFFEA580C)
                                                : _AppColors.textSub),
                                      ),
                                    ],
                                  ),

                                  // ── نسبة الإشغال ──
                                  if (totalUnits > 0) ...[
                                    const SizedBox(height: 12),
                                    Row(
                                      children: [
                                        const Text('نسبة الإشغال',
                                            style: TextStyle(
                                                color: _AppColors.textSub,
                                                fontSize: 11.5,
                                                fontWeight: FontWeight.w600)),
                                        const Spacer(),
                                        Text('${(occupancy * 100).round()}٪',
                                            style: const TextStyle(
                                                color: _AppColors.textDark,
                                                fontSize: 12,
                                                fontWeight: FontWeight.w800)),
                                      ],
                                    ),
                                    const SizedBox(height: 6),
                                    ClipRRect(
                                      borderRadius: BorderRadius.circular(6),
                                      child: TweenAnimationBuilder<double>(
                                        tween: Tween<double>(begin: 0, end: occupancy),
                                        duration: const Duration(milliseconds: 900),
                                        curve: Curves.easeOutCubic,
                                        builder: (context, value, _) =>
                                            LinearProgressIndicator(
                                          value: value,
                                          minHeight: 7,
                                          backgroundColor: _AppColors.borderGray,
                                          valueColor:
                                              const AlwaysStoppedAnimation<Color>(
                                                  _AppColors.goldPrimary),
                                        ),
                                      ),
                                    ),
                                  ],

                                  // ── التذييل ──
                                  Container(
                                    height: 1,
                                    margin: const EdgeInsets.symmetric(
                                        vertical: 12),
                                    color: neutral
                                        ? _AppColors.borderGray
                                        : accent.withOpacity(0.20),
                                  ),
                                  Row(
                                    children: [
                                      const Text('عرض الشقق',
                                          style: TextStyle(
                                              color: _AppColors.goldDark,
                                              fontSize: 13.5,
                                              fontWeight: FontWeight.w800)),
                                      const SizedBox(width: 2),
                                      const Icon(Icons.chevron_left_rounded,
                                          color: _AppColors.goldDark, size: 20),
                                      const Spacer(),
                                      _cardIconBtn(
                                        icon: Icons.edit_rounded,
                                        color: const Color(0xFF2563EB),
                                        tooltip: 'تعديل',
                                        onTap: () => _go(EditPropertyPage(
                                            propertyId: propertyId,
                                            data: data)),
                                      ),
                                      const SizedBox(width: 8),
                                      _cardIconBtn(
                                        icon: Icons.more_horiz_rounded,
                                        color: _AppColors.textBody,
                                        tooltip: 'خيارات',
                                        onTap: () => _showPropertyMenu(context,
                                            propertyId, propertyName, data),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }

  /// إطار مرتفع: حافة سفلية بلون الحالة + ظل مزدوج
  Widget _raised({
    required Widget child,
    required Color edge,
    double radius = 18,
    double depth = 5,
    EdgeInsetsGeometry? margin,
  }) {
    return Container(
      margin: margin,
      padding: EdgeInsets.only(bottom: depth),
      decoration: BoxDecoration(
        color: edge,
        borderRadius: BorderRadius.circular(radius),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.10),
            blurRadius: 4,
            offset: const Offset(0, 2),
          ),
          BoxShadow(
            color: edge.withOpacity(0.35),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: child,
    );
  }

  Widget _iconLine(IconData icon, String text) {
    return Row(
      children: [
        Icon(icon, color: _AppColors.textSub, size: 14),
        const SizedBox(width: 4),
        Expanded(
          child: Text(text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                  color: _AppColors.textBody,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600)),
        ),
      ],
    );
  }

  Widget _propStatusPill(String text, IconData icon, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: Color.alphaBlend(color.withOpacity(0.10), _AppColors.whiteCard),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withOpacity(0.30)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: color, size: 13),
          const SizedBox(width: 4),
          Flexible(
            child: Text(text,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                    color: color, fontSize: 11, fontWeight: FontWeight.w800)),
          ),
        ],
      ),
    );
  }

  Widget _propStat(IconData icon, String value, String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 6),
      decoration: BoxDecoration(
        color: const Color(0xFFF8F8F8),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _AppColors.borderGray.withOpacity(0.8)),
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 14, color: color.withOpacity(0.8)),
              const SizedBox(width: 4),
              Text(value,
                  style: TextStyle(
                      color: color,
                      fontSize: 17,
                      fontWeight: FontWeight.w900,
                      height: 1.1)),
            ],
          ),
          const SizedBox(height: 2),
          Text(label,
              style: const TextStyle(
                  color: _AppColors.textSub,
                  fontSize: 10.5,
                  fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }

  Widget _cardIconBtn({
    required IconData icon,
    required Color color,
    required VoidCallback onTap,
    String? tooltip,
  }) {
    final btn = Material(
      color: Color.alphaBlend(color.withOpacity(0.09), _AppColors.whiteCard),
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: onTap,
        child: Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: color.withOpacity(0.22)),
          ),
          child: Icon(icon, color: color, size: 18),
        ),
      ),
    );
    return tooltip == null ? btn : Tooltip(message: tooltip, child: btn);
  }

  void _showPropertyMenu(BuildContext context, String propertyId,
      String propertyName, Map<String, dynamic> data) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (_) => Container(
        decoration: const BoxDecoration(
          color: _AppColors.whiteCard,
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 40,
                height: 4,
                margin: const EdgeInsets.only(top: 12, bottom: 8),
                decoration: BoxDecoration(
                  color: _AppColors.borderGray,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
              _buildMenuItem(
                icon: Icons.edit_rounded,
                title: 'تعديل العقار',
                onTap: () {
                  Navigator.pop(context);
                  Navigator.push(
                      context,
                      MaterialPageRoute(
                          builder: (_) => EditPropertyPage(
                              propertyId: propertyId, data: data)));
                },
              ),
              Divider(
                  height: 1,
                  color: _AppColors.borderGray,
                  indent: 16,
                  endIndent: 16),
              _buildMenuItem(
                icon: Icons.delete_rounded,
                title: 'حذف العقار',
                iconColor: Colors.red.shade500,
                textColor: Colors.red.shade600,
                onTap: () {
                  Navigator.pop(context);
                  _deleteProperty(propertyId, propertyName);
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _placeholderImage(double size) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: const Color.fromRGBO(218, 212, 27, 1),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _AppColors.borderGray, width: 1),
      ),
      child: Center(
        child: Icon(
          Icons.add_business_rounded,
          color: const Color.fromARGB(255, 32, 3, 162),
          size: size * 0.52,
        ),
      ),
    );
  }

  Widget _dialogActionButton({
    required String label,
    required Color color,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
        decoration: BoxDecoration(
            color: color, borderRadius: BorderRadius.circular(12)),
        child: Text(label,
            style: const TextStyle(
                color: Colors.white, fontWeight: FontWeight.w700)),
      ),
    );
  }

  // ─────────────────────────────────────────────
  //  AppBar أبيض
  // ─────────────────────────────────────────────
  PreferredSizeWidget _buildAdaptiveAppBar(BuildContext context) {
    final isMobile = Responsive.isMobile(context);
    final horizontalPadding = isMobile ? 14.0 : 24.0;

    return PreferredSize(
      preferredSize: const Size.fromHeight(78),
      child: Container(
        decoration: const BoxDecoration(
          color: _AppColors.navyDark,
          boxShadow: [
            BoxShadow(
              color: Color(0x33000000),
              blurRadius: 12,
              offset: Offset(0, 3),
            ),
          ],
        ),
        child: SafeArea(
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: horizontalPadding),
            child: Row(
              textDirection: TextDirection.rtl,
              children: [
                AnimatedMascanLogo(size: isMobile ? 44 : 56, tile: false),

                const SizedBox(width: 10),

                // اسم التطبيق + ترحيب
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        "MASCAN",
                        style: TextStyle(
                          color: _AppColors.goldAccent,
                          fontSize: Responsive.fontSize(context, 20),
                          fontWeight: FontWeight.w800,
                          letterSpacing: 1.5,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        "مرحباً، $_userName",
                        style: TextStyle(
                          color: Colors.white70,
                          fontSize: Responsive.fontSize(context, 11),
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),

                // زر الإشعارات
                StreamBuilder<int>(
                  stream: _getNotificationsCount(),
                  builder: (context, snapshot) {
                    final count = snapshot.data ?? 0;
                    return Stack(
                      clipBehavior: Clip.none,
                      children: [
                        _appBarIcon(
                          icon: Icons.notifications_none_rounded,
                          color: Colors.white70,
                          onTap: () => Navigator.push(
                              context,
                              MaterialPageRoute(
                                  builder: (_) => const NotificationsPage())),
                        ),
                        if (count > 0)
                          Positioned(
                            top: -2,
                            right: -2,
                            child: Container(
                              width: 18,
                              height: 18,
                              decoration: const BoxDecoration(
                                shape: BoxShape.circle,
                                gradient: LinearGradient(colors: [
                                  Color(0xFFFF6B6B),
                                  Color(0xFFEE0979)
                                ]),
                              ),
                              child: Center(
                                child: Text("$count",
                                    style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 10,
                                        fontWeight: FontWeight.bold)),
                              ),
                            ),
                          ),
                      ],
                    );
                  },
                ),
                const SizedBox(width: 8),

                // قائمة الجوال
                if (isMobile)
                  GestureDetector(
                    onTap: () => _showCustomMenu(context),
                    child: Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.10),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: Colors.white24),
                      ),
                      child: const Icon(Icons.more_vert,
                          color: Colors.white70, size: 20),
                    ),
                  ),

                // أزرار الويب
                if (!isMobile) ...[
                  _appBarIcon(
                    icon: Icons.dashboard_rounded,
                    color: Colors.white70,
                    tooltip: 'لوحة التحكم',
                    onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                            builder: (_) => const DashboardPage())),
                  ),
                  const SizedBox(width: 8),
                  _appBarIcon(
                    icon: Icons.table_view_rounded,
                    color: const Color(0xFF4ADE80),
                    tooltip: 'تصدير Excel',
                    onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                            builder: (_) => const ContractsExcelExportPage())),
                  ),
                  const SizedBox(width: 8),
                  _appBarIcon(
                    icon: Icons.devices_rounded,
                    color: Colors.orange.shade300,
                    tooltip: 'طلبات الأجهزة',
                    onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                            builder: (_) => const DeviceRequestsPage())),
                  ),
                  _appBarIcon(
                    icon: Icons.archive_rounded,
                    color: Colors.lightBlue.shade300,
                    tooltip: 'أرشيف المستأجرين',
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const TenantsArchivePage(),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  _appBarIcon(
                    icon: Icons.receipt_long_rounded,
                    color: _AppColors.goldAccent,
                    tooltip: 'الفواتير',
                    onTap: _openBillsLink,
                  ),
                  const SizedBox(width: 8),
                  _appBarIcon(
                    icon: Icons.logout_rounded,
                    color: Colors.red.shade300,
                    tooltip: 'تسجيل الخروج',
                    onTap: _showLogoutDialog,
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ─────────────────────────────────────────────
  //  قائمة Bottom Sheet – ثيم أبيض
  // ─────────────────────────────────────────────
  void _showCustomMenu(BuildContext context) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (context) => Container(
        decoration: const BoxDecoration(
          color: _AppColors.whiteCard,
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // مقبض
              Container(
                width: 40,
                height: 4,
                margin: const EdgeInsets.only(top: 12, bottom: 8),
                decoration: BoxDecoration(
                  color: _AppColors.borderGray,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
              _buildMenuItem(
                icon: Icons.dashboard,
                title: 'لوحة التحكم',
                onTap: () {
                  Navigator.pop(context);
                  Navigator.push(context,
                      MaterialPageRoute(builder: (_) => const DashboardPage()));
                },
              ),
              Divider(
                  height: 1,
                  color: _AppColors.borderGray,
                  indent: 16,
                  endIndent: 16),
              _buildMenuItem(
                icon: Icons.table_view,
                title: 'تصدير Excel',
                iconColor: const Color(0xFF16A34A),
                onTap: () {
                  Navigator.pop(context);
                  Navigator.push(
                      context,
                      MaterialPageRoute(
                          builder: (_) => const ContractsExcelExportPage()));
                },
              ),
              Divider(
                  height: 1,
                  color: _AppColors.borderGray,
                  indent: 16,
                  endIndent: 16),
              _buildMenuItem(
                icon: Icons.devices,
                title: 'طلبات الأجهزة',
                iconColor: Colors.orange.shade700,
                onTap: () {
                  Navigator.pop(context);
                  Navigator.push(
                      context,
                      MaterialPageRoute(
                          builder: (_) => const DeviceRequestsPage()));
                },
              ),
              Divider(
                  height: 1,
                  color: _AppColors.borderGray,
                  indent: 16,
                  endIndent: 16),
              _buildMenuItem(
                icon: Icons.archive_rounded,
                title: 'أرشيف المستأجرين',
                onTap: () {
                  Navigator.pop(context);
                  Navigator.push(
                      context,
                      MaterialPageRoute(
                          builder: (_) => const TenantsArchivePage()));
                },
              ),
              Divider(
                  height: 1,
                  color: _AppColors.borderGray,
                  indent: 16,
                  endIndent: 16),
              _buildMenuItem(
                icon: Icons.receipt_long_rounded,
                title: 'الفواتير',
                iconColor: _AppColors.goldPrimary,
                onTap: () {
                  Navigator.pop(context);
                  _openBillsLink();
                },
              ),

              Divider(
                  height: 1,
                  color: _AppColors.borderGray,
                  indent: 16,
                  endIndent: 16),
              _buildMenuItem(
                icon: Icons.logout,
                title: 'تسجيل الخروج',
                iconColor: Colors.red.shade500,
                textColor: Colors.red.shade600,
                onTap: () {
                  Navigator.pop(context);
                  _showLogoutDialog();
                },
              ),
              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMenuItem({
    required IconData icon,
    required String title,
    required VoidCallback onTap,
    Color iconColor = const Color(0xFF444444),
    Color textColor = _AppColors.textDark,
  }) {
    return ListTile(
      leading: Icon(icon, color: iconColor, size: 26),
      title: Text(title,
          style: TextStyle(
              color: textColor, fontSize: 15, fontWeight: FontWeight.w600)),
      onTap: onTap,
      trailing: Icon(Icons.chevron_left, color: _AppColors.textHint),
      contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
      minLeadingWidth: 36,
    );
  }

  Widget _appBarIcon({
    required IconData icon,
    required VoidCallback onTap,
    Color? color,
    String? tooltip,
  }) {
    final button = GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: Colors.white.withOpacity(0.08),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: Colors.white24),
        ),
        child: Icon(icon, color: color ?? Colors.white70, size: 20),
      ),
    );
    if (tooltip != null) return Tooltip(message: tooltip, child: button);
    return button;
  }

  void _showLogoutDialog() {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: _AppColors.whiteCard,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: const Text("تسجيل الخروج",
            style: TextStyle(
                color: _AppColors.textDark, fontWeight: FontWeight.bold)),
        content: const Text("هل تريد تسجيل الخروج؟",
            style: TextStyle(color: _AppColors.textBody)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text("إلغاء",
                style: TextStyle(
                    color: _AppColors.goldPrimary,
                    fontWeight: FontWeight.w700)),
          ),
          _dialogActionButton(
            label: "خروج",
            color: Colors.red.shade700,
            onTap: () {
              Navigator.pop(context);
              _logout();
            },
          ),
        ],
      ),
    );
  }

  // ─────────────────────────────────────────────
  //  build الرئيسي
  // ─────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    final bottomNavIconSize =
        Responsive.iconSize(context, small: 22, medium: 26, large: 30);
    final bottomNavLabelSize = Responsive.fontSize(context, 11);
    final selectedLabelSize = Responsive.fontSize(context, 12);
    final isDesktop = Responsive.isDesktop(context);

    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onTap: _resetIdleTimer,
      onPanDown: (_) => _resetIdleTimer(),
      child: Scaffold(
        backgroundColor: _AppColors.whiteBg,
        appBar: _buildAdaptiveAppBar(context),
        body: isDesktop
            ? Row(
                textDirection: TextDirection.rtl,
                children: [
                  _buildSidebar(context),
                  Expanded(child: _buildMainContent()),
                ],
              )
            : _buildMainContent(),

        // ─────────────────────────────────────────────
        //  شريط التنقل السفلي – للجوال والأجهزة اللوحية فقط
        // ─────────────────────────────────────────────
        bottomNavigationBar: isDesktop
            ? null
            : Container(
                decoration: BoxDecoration(
                  color: _AppColors.navyDark,
                  borderRadius: BorderRadius.circular(0),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.18),
                      blurRadius: 20,
                      offset: const Offset(0, 6),
                    ),
                  ],
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(0),
                  child: BottomNavigationBar(
                    backgroundColor: _AppColors.navyDark,
                    type: BottomNavigationBarType.fixed,
                    selectedItemColor: _AppColors.goldPrimary,
                    unselectedItemColor: Colors.white54,
                    currentIndex: 0,
                    showUnselectedLabels: true,
                    selectedLabelStyle: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: selectedLabelSize,
                        color: _AppColors.goldPrimary),
                    unselectedLabelStyle: TextStyle(
                        fontSize: bottomNavLabelSize,
                        color: const Color.from(
                            alpha: 0.878,
                            red: 0.941,
                            green: 0.937,
                            blue: 0.937)),
                    onTap: (index) {
                      if (index == 0) return;
                      if (index == 1)
                        Navigator.push(
                            context,
                            MaterialPageRoute(
                                builder: (_) => const TenantsListPage()));
                      if (index == 2)
                        Navigator.push(
                            context,
                            MaterialPageRoute(
                                builder: (_) => const AddPropertyPage()));
                      if (index == 3)
                        Navigator.push(
                            context,
                            MaterialPageRoute(
                                builder: (_) => const DuePaymentsPage()));
                      if (index == 4)
                        Navigator.push(
                            context,
                            MaterialPageRoute(
                                builder: (_) => const OwnersPage()));
                    },
                    items: [
                      BottomNavigationBarItem(
                        icon: Icon(Icons.home_rounded, size: bottomNavIconSize),
                        activeIcon: PopIn(
                          child:
                              Icon(Icons.home_rounded, size: bottomNavIconSize),
                        ),
                        label: "الرئيسية",
                      ),
                      BottomNavigationBarItem(
                        icon: Icon(Icons.people_alt_rounded,
                            size: bottomNavIconSize),
                        label: "المستأجرين",
                      ),
                      BottomNavigationBarItem(
                        icon: Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: _AppColors.goldPrimary,
                            boxShadow: [
                              BoxShadow(
                                color: _AppColors.goldPrimary.withOpacity(0.45),
                                blurRadius: 12,
                              ),
                            ],
                          ),
                          child: Icon(Icons.add_rounded,
                              color: Colors.white, size: bottomNavIconSize),
                        ),
                        label: "إضافة عقار",
                      ),
                      BottomNavigationBarItem(
                        icon: Icon(Icons.payments_rounded,
                            size: bottomNavIconSize),
                        label: "الدفعات",
                      ),
                      BottomNavigationBarItem(
                        icon: Icon(Icons.add_business_rounded,
                            size: bottomNavIconSize),
                        label: "الملاك",
                      ),
                    ],
                  ),
                ),
              ),
      ),
    );
  }

  // ─────────────────────────────────────────────
  //  الشريط الجانبي للشاشات الكبيرة (ويب / حاسوب)
  // ─────────────────────────────────────────────
  Widget _buildSidebar(BuildContext context) {
    return Container(
      width: 232,
      color: _AppColors.navyDark,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 22),
          _sidebarItem(
            icon: Icons.home_rounded,
            label: "الرئيسية",
            selected: true,
            onTap: () {},
          ),
          _sidebarItem(
            icon: Icons.people_alt_rounded,
            label: "المستأجرين",
            onTap: () => Navigator.push(context,
                MaterialPageRoute(builder: (_) => const TenantsListPage())),
          ),
          _sidebarItem(
            icon: Icons.add_circle_rounded,
            label: "إضافة عقار",
            onTap: () => Navigator.push(context,
                MaterialPageRoute(builder: (_) => const AddPropertyPage())),
          ),
          _sidebarItem(
            icon: Icons.payments_rounded,
            label: "الدفعات",
            onTap: () => Navigator.push(context,
                MaterialPageRoute(builder: (_) => const DuePaymentsPage())),
          ),
          _sidebarItem(
            icon: Icons.add_business_rounded,
            label: "الملاك",
            onTap: () => Navigator.push(
                context, MaterialPageRoute(builder: (_) => const OwnersPage())),
          ),
          _sidebarItem(
            icon: Icons.receipt_long_rounded,
            label: "الفواتير",
            onTap: _openBillsLink,
          ),
          const Spacer(),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Divider(color: Colors.white.withOpacity(0.14), height: 1),
          ),
          const SizedBox(height: 8),
          _sidebarItem(
            icon: Icons.logout_rounded,
            label: "تسجيل الخروج",
            iconColor: Colors.red.shade300,
            onTap: _showLogoutDialog,
          ),
          const SizedBox(height: 18),
        ],
      ),
    );
  }

  Widget _sidebarItem({
    required IconData icon,
    required String label,
    bool selected = false,
    Color? iconColor,
    required VoidCallback onTap,
  }) {
    final color =
        iconColor ?? (selected ? _AppColors.goldPrimary : Colors.white70);
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          margin: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
          decoration: BoxDecoration(
            color: selected
                ? _AppColors.goldPrimary.withOpacity(0.14)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(12),
            border: selected
                ? Border.all(color: _AppColors.goldPrimary.withOpacity(0.35))
                : null,
          ),
          child: Row(
            textDirection: TextDirection.rtl,
            children: [
              Icon(icon, color: color, size: 21),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  label,
                  style: TextStyle(
                    color: color,
                    fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                    fontSize: 14,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ─────────────────────────────────────────────
  //  المحتوى الرئيسي — موحّد لكل أحجام الشاشات
  // ─────────────────────────────────────────────
  Widget _buildMainContent() {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 1320),
                  child: Column(
                    children: [
                      const SizedBox(height: 18),
                      // ─── عنوان عقاراتك ───
                      Padding(
                        padding: EdgeInsets.symmetric(
                            horizontal: Responsive.padding(context,
                                small: 18, medium: 22, large: 30)),
                        child: Directionality(
                          textDirection: TextDirection.rtl,
                          child: LayoutBuilder(
                            builder: (context, constraints) {
                              final titleBlock = Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    "عقاراتك",
                                    style: TextStyle(
                                      color: _AppColors.textDark,
                                      fontSize: Responsive.fontSize(
                                        context,
                                        Responsive.isTablet(context) ? 30 : 24,
                                      ),
                                      fontWeight: FontWeight.w900,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    "إدارة جميع عقاراتك من مكان واحد",
                                    style: TextStyle(
                                      color: _AppColors.goldPrimary,
                                      fontSize:
                                          Responsive.fontSize(context, 12),
                                      fontWeight: FontWeight.w500,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ],
                              );

                              final searchField = TextField(
                                controller: _searchController,
                                onChanged: (_) => setState(() {}),
                                decoration: InputDecoration(
                                  hintText:
                                      'ابحث باسم صاحب العقار أو رقم الجوال',
                                  hintStyle: const TextStyle(fontSize: 13),
                                  prefixIcon: const Icon(Icons.search),
                                  filled: true,
                                  fillColor: Colors.white,
                                  contentPadding:
                                      const EdgeInsets.symmetric(vertical: 14),
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                ),
                              );

                              // شاشات ضيقة: العنوان فوق، البحث بعرض كامل تحته
                              if (constraints.maxWidth < 640) {
                                return Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    titleBlock,
                                    const SizedBox(height: 14),
                                    SizedBox(height: 48, child: searchField),
                                  ],
                                );
                              }

                              // شاشات واسعة: عنوان على اليمين + بحث على اليسار بعرض مرن
                              return Row(
                                crossAxisAlignment: CrossAxisAlignment.center,
                                children: [
                                  Flexible(child: titleBlock),
                                  const SizedBox(width: 16),
                                  ConstrainedBox(
                                    constraints: const BoxConstraints(
                                      minWidth: 200,
                                      maxWidth: 320,
                                    ),
                                    child: SizedBox(
                                        height: 50, child: searchField),
                                  ),
                                ],
                              );
                            },
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),
                      // ─── بطاقات الإحصائيات ───
                      FadeSlideIn(child: _buildStatsSection()),
                      const SizedBox(height: 16),
                      // ─── قسم التنبيهات ───
                      FadeSlideIn(
                        delay: const Duration(milliseconds: 120),
                        child: _buildAlertsSection(),
                      ),
                      const SizedBox(height: 16),
                      // ─── قائمة العقارات ───
                      StreamBuilder<QuerySnapshot>(
                        stream: FirebaseFirestore.instance
                            .collection('properties')
                            .where('userId', isEqualTo: _userId)
                            .orderBy('createdAt', descending: true)
                            .snapshots(),
                        builder: (context, snapshot) {
                          if (snapshot.hasError) {
                            return const Center(
                                child: Text("حدث خطأ",
                                    style:
                                        TextStyle(color: _AppColors.textBody)));
                          }
                          if (snapshot.connectionState ==
                              ConnectionState.waiting) {
                            return const Padding(
                              padding: EdgeInsets.symmetric(vertical: 40),
                              child: Center(
                                child: CircularProgressIndicator(
                                    color: _AppColors.goldPrimary,
                                    strokeWidth: 2.5),
                              ),
                            );
                          }
                          final search =
                              _searchController.text.trim().toLowerCase();

                          final docs = snapshot.data!.docs.where((doc) {
                            final data = doc.data() as Map<String, dynamic>;

                            final ownerName = (data['ownerName'] ?? '')
                                .toString()
                                .toLowerCase();

                            final phone = (data['phone'] ?? '').toString();

                            return ownerName.contains(search) ||
                                phone.contains(search);
                          }).toList();

                          if (docs.isEmpty) return _emptyState();

                          return Padding(
                            padding: EdgeInsets.symmetric(
                              horizontal: Responsive.padding(
                                context,
                                small: 16,
                                medium: 20,
                                large: 28,
                              ),
                            ),
                            child: _buildPropertyGrid(docs),
                          );
                        },
                      ),
                      const SizedBox(height: 20),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ─────────────────────────────────────────────
  //  شبكة بطاقات العقارات — عمود واحد على الجوال،
  //  وشبكة متعددة الأعمدة على الأجهزة اللوحية والحاسوب
  // ─────────────────────────────────────────────
  Widget _buildPropertyGrid(List<QueryDocumentSnapshot> docs) {
    return LayoutBuilder(builder: (context, constraints) {
      int columns = 1;
      if (constraints.maxWidth >= 1100) {
        columns = 3;
      } else if (constraints.maxWidth >= 700) {
        columns = 2;
      }

      Widget cardFor(QueryDocumentSnapshot doc) {
        final data = doc.data() as Map<String, dynamic>;
        return FadeSlideIn(
          id: 'property_${doc.id}',
          index: docs.indexOf(doc),
          child: PressScale(
            scale: 0.985,
            child: buildPropertyCard(
            propertyId: doc.id,
            propertyName: data['city'] ?? '',
            district: data['district'] ?? '',
            owner: data['owner'] ?? '',
            phone: data['phone'] ?? '',
            data: data,
          ),
          ),
        );
      }

      if (columns == 1) {
        return Column(children: docs.map(cardFor).toList());
      }

      const spacing = 14.0;
      final cardWidth =
          (constraints.maxWidth - spacing * (columns - 1)) / columns;
      return Wrap(
        textDirection: TextDirection.rtl,
        alignment: WrapAlignment.start,
        spacing: spacing,
        runSpacing: 0,
        children: docs
            .map((doc) => SizedBox(width: cardWidth, child: cardFor(doc)))
            .toList(),
      );
    });
  }

  // ─────────────────────────────────────────────
  //  بطاقات الإحصائيات الأربع
  // ─────────────────────────────────────────────
  Widget _buildStatsSection() {
    final hPad = Responsive.padding(context, small: 16, medium: 20, large: 28);
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection('properties')
          .where('userId', isEqualTo: _userId)
          .snapshots(),
      builder: (context, propSnap) {
        final propDocs = propSnap.data?.docs ?? [];
        final totalProps = propDocs.length;
        final propertyIds = propDocs.map((d) => d.id).toList();

        // إذا لم تتوفر عقارات بعد، نعرض 0 للكل
        if (propertyIds.isEmpty) {
          return Padding(
            padding: EdgeInsets.symmetric(horizontal: hPad),
            child: Directionality(
              textDirection: TextDirection.rtl,
              child: _statsRow([
                _statCard(
                    icon: Icons.door_front_door_rounded,
                    iconColor: const Color(0xFFEA580C),
                    iconBg: const Color(0xFFFEF3C7),
                    title: "الشقق الشاغرة",
                    value: "0",
                    unit: "وحدة"),
                _statCard(
                    icon: Icons.credit_card_rounded,
                    iconColor: const Color(0xFFDC2626),
                    iconBg: const Color(0xFFFEE2E2),
                    onTap: () => _go(const DuePaymentsPage()),
                    title: "الدفعات المستحقة",
                    value: "0",
                    unit: "دفعات"),
                _statCard(
                    icon: Icons.people_alt_rounded,
                    iconColor: const Color(0xFF7C3AED),
                    iconBg: const Color(0xFFEDE9FE),
                    onTap: () => _go(const TenantsListPage()),
                    title: "الوحدات المؤجرة",
                    value: "0",
                    unit: "وحدة"),
                _statCard(
                    icon: Icons.add_business_rounded,
                    iconColor: _AppColors.goldPrimary,
                    iconBg: const Color(0xFFFEF3C7),
                    title: "إجمالي العقارات",
                    value: "$totalProps",
                    unit: "عقار"),
              ]),
            ),
          );
        }

        // جلب الشقق من خلال propertyIds (بحد أقصى 10 في كل استعلام)
        final aptStream = propertyIds.length <= 30
            ? FirebaseFirestore.instance
                .collection('apartments')
                .where('propertyId', whereIn: propertyIds)
                .snapshots()
            : FirebaseFirestore.instance
                .collection('apartments')
                .where('propertyId', whereIn: propertyIds.take(10).toList())
                .snapshots();

        return StreamBuilder<QuerySnapshot>(
          stream: aptStream,
          builder: (context, aptSnap) {
            return StreamBuilder<QuerySnapshot>(
              stream: FirebaseFirestore.instance
                  .collection('contracts')
                  .where('userId', isEqualTo: _userId)
                  .snapshots(),
              builder: (context, contractSnap) {
                final contractDocs = contractSnap.data?.docs ?? [];
                final rentedUnits = contractDocs.length;
                final totalApts = aptSnap.data?.docs.length ?? 0;
                final vacantApts =
                    (totalApts - rentedUnits).clamp(0, totalApts);
                final now = DateTime.now();

                int duePayments = 0;

                for (var doc in contractDocs) {
                  final d = doc.data() as Map<String, dynamic>;

                  // الدفعات المستحقة داخل installments
                  final installments = d['installments'];
                  if (installments is List) {
                    for (var inst in installments) {
                      if (inst is Map) {
                        final isPaid = inst['isPaid'] == true;
                        final dueDate = inst['dueDate'];
                        if (!isPaid &&
                            dueDate != null &&
                            dueDate.toString().isNotEmpty) {
                          try {
                            final dt = parseDate(dueDate.toString());

                            if (dt == null) continue;

                            if (!dt.isAfter(now)) {
                              duePayments++;
                            }
                          } catch (_) {}
                        }
                      }
                    }
                  }
                }

                return Padding(
                  padding: EdgeInsets.symmetric(horizontal: hPad),
                  child: Directionality(
                    textDirection: TextDirection.rtl,
                    child: _statsRow([
                      _statCard(
                        icon: Icons.door_front_door_rounded,
                        iconColor: const Color(0xFFEA580C),
                        iconBg: const Color(0xFFFEF3C7),
                        title: "الشقق الشاغرة",
                        value: "$vacantApts",
                        unit: "وحدة",
                      ),
                      _statCard(
                        icon: Icons.credit_card_rounded,
                        iconColor: const Color(0xFFDC2626),
                        iconBg: const Color(0xFFFEE2E2),
                        onTap: () => _go(const DuePaymentsPage()),
                        title: "الدفعات المستحقة",
                        value: "$duePayments",
                        unit: "دفعات",
                      ),
                      _statCard(
                        icon: Icons.people_alt_rounded,
                        iconColor: const Color(0xFF7C3AED),
                        iconBg: const Color(0xFFEDE9FE),
                        onTap: () => _go(const TenantsListPage()),
                        title: "الوحدات المؤجرة",
                        value: "$rentedUnits",
                        unit: "وحدة",
                      ),
                      _statCard(
                        icon: Icons.apartment_rounded,
                        iconColor: _AppColors.goldPrimary,
                        iconBg: const Color(0xFFFEF3C7),
                        title: "إجمالي العقارات",
                        value: "$totalProps",
                        unit: "عقار",
                      ),
                    ]),
                  ),
                );
              },
            );
          },
        );
      },
    );
  }

  // ─────────────────────────────────────────────
  //  صف/شبكة بطاقات الإحصائيات — متجاوب:
  //  4 أعمدة على الشاشات العريضة، 2×2 على الجوال
  // ─────────────────────────────────────────────
  Widget _statsRow(List<Widget> cards) {
    return LayoutBuilder(builder: (context, constraints) {
      const spacing = 10.0;
      if (constraints.maxWidth >= 600) {
        return Row(
          children: [
            for (int i = 0; i < cards.length; i++) ...[
              if (i > 0) const SizedBox(width: spacing),
              Expanded(child: cards[i]),
            ],
          ],
        );
      }
      final cardWidth = (constraints.maxWidth - spacing) / 2;
      return Wrap(
        spacing: spacing,
        runSpacing: spacing,
        children:
            cards.map((c) => SizedBox(width: cardWidth, child: c)).toList(),
      );
    });
  }

  Widget _statCard({
    required IconData icon,
    required Color iconColor,
    required Color iconBg,
    required String title,
    required String value,
    required String unit,
    VoidCallback? onTap,
  }) {
    final card = Container(
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
      decoration: BoxDecoration(
        color: _AppColors.whiteCard,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _AppColors.borderGray, width: 1),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.all(7),
            decoration: BoxDecoration(
              color: iconBg,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: iconColor, size: 18),
          ),
          const SizedBox(height: 6),
          Text(
            title,
            style: const TextStyle(
              color: _AppColors.textSub,
              fontSize: 10.5,
              fontWeight: FontWeight.w600,
            ),
            textAlign: TextAlign.center,
            maxLines: 2,
          ),
          const SizedBox(height: 2),
          CountUpText(
            value,
            style: const TextStyle(
              color: _AppColors.textDark,
              fontSize: 18,
              fontWeight: FontWeight.w800,
            ),
          ),
          Text(
            unit,
            style: const TextStyle(
              color: _AppColors.textSub,
              fontSize: 10,
            ),
          ),
        ],
      ),
    );
    return _raised(
      radius: 14,
      depth: 4,
      edge: Color.alphaBlend(iconColor.withOpacity(0.45), _AppColors.whiteCard),
      child: onTap == null
          ? card
          : Material(
              color: Colors.transparent,
              child: InkWell(
                borderRadius: BorderRadius.circular(14),
                onTap: onTap,
                child: card,
              ),
            ),
    );
  }

  // ─────────────────────────────────────────────
  //  قسم التنبيهات المهمة
  // ─────────────────────────────────────────────
  Widget _buildAlertsSection() {
    final hPad = Responsive.padding(context, small: 16, medium: 20, large: 28);
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection('contracts')
          .where('userId', isEqualTo: _userId)
          .snapshots(),
      builder: (context, snapshot) {
        final docs = snapshot.data?.docs ?? [];
        final now = DateTime.now();

        int expiringSoon = 0;
        int overduePayments = 0;
        double overdueAmount = 0;
        int expiredContracts = 0;
        bool allContractsActive = true;

        for (var doc in docs) {
          final d = doc.data() as Map<String, dynamic>;
          final rentAmount =
              double.tryParse(d['rentAmount']?.toString() ?? '0') ?? 0;

          final endDate = d['endDate'];

          if (endDate != null && endDate.toString().isNotEmpty) {
            final dt = parseDate(endDate.toString());

            if (dt != null) {
              final today = DateTime(
                now.year,
                now.month,
                now.day,
              );

              final contractEnd = DateTime(
                dt.year,
                dt.month,
                dt.day,
              );

              final daysLeft = contractEnd.difference(today).inDays;

              if (daysLeft >= 0 && daysLeft <= 15) {
                expiringSoon++;
              }

              if (contractEnd.isBefore(today)) {
                allContractsActive = false;
                expiredContracts++;
              }
            }
          }

          // دفعات متأخرة داخل installments
          final installments = d['installments'];
          if (installments is List) {
            for (var inst in installments) {
              if (inst is Map) {
                final isPaid = inst['isPaid'] == true;
                final dueDate = inst['dueDate'];
                if (!isPaid &&
                    dueDate != null &&
                    dueDate.toString().isNotEmpty) {
                  try {
                    final dt = parseDate(dueDate.toString());

                    if (dt == null) continue;

                    if (dt.isBefore(now)) {
                      overduePayments++;
                      overdueAmount += rentAmount /
                          (installments.length > 0 ? installments.length : 1);
                    }
                  } catch (_) {}
                }
              }
            }
          }
        }

        return Padding(
          padding: EdgeInsets.symmetric(horizontal: hPad),
          child: Directionality(
            textDirection: TextDirection.rtl,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.notifications_active_rounded,
                        color: _AppColors.textDark, size: 18),
                    const SizedBox(width: 6),
                    const Text(
                      "تنبيهات مهمة",
                      style: TextStyle(
                        color: _AppColors.textDark,
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const Spacer(),
                    GestureDetector(
                      onTap: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                              builder: (_) => const NotificationsPage())),
                      child: const Text(
                        "عرض الكل  <",
                        style: TextStyle(
                          color: _AppColors.goldPrimary,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                _alertsRow([
                  // بطاقة العقود النشطة
                  _alertCard(
                    onTap: () => _go(const NotificationsPage()),
                    bgColor: allContractsActive
                        ? const Color(0xFFDCFCE7)
                        : const Color(0xFFFEF9EC),
                    borderColor: allContractsActive
                        ? const Color(0xFF86EFAC)
                        : const Color(0xFFFCD34D),
                    icon: allContractsActive
                        ? Icons.check_circle_rounded
                        : Icons.warning_amber_rounded,
                    iconColor: allContractsActive
                        ? const Color(0xFF16A34A)
                        : const Color(0xFFD97706),
                    title: expiredContracts == 0
                        ? "جميع العقود نشطة"
                        : expiredContracts == 1
                            ? "عقد منتهي"
                            : "$expiredContracts عقود منتهية",
                    subtitle: expiredContracts == 0
                        ? "لا يوجد عقود منتهية"
                        : "راجع العقود المنتهية",
                    titleColor: allContractsActive
                        ? const Color(0xFF16A34A)
                        : const Color(0xFFB45309),
                  ),
                  // بطاقة عقد ينتهي قريبًا
                  // بطاقة العقود التي تحتاج متابعة
                  _alertCard(
                    onTap: () => _go(const NotificationsPage()),
                    bgColor: (expiredContracts + expiringSoon) > 0
                        ? const Color(0xFFFEF9EC)
                        : const Color(0xFFF0F9FF),
                    borderColor: (expiredContracts + expiringSoon) > 0
                        ? const Color(0xFFFCD34D)
                        : const Color(0xFFBAE6FD),
                    icon: Icons.calendar_today_rounded,
                    iconColor: (expiredContracts + expiringSoon) > 0
                        ? const Color(0xFFD97706)
                        : const Color(0xFF0284C7),
                    title: (expiredContracts + expiringSoon) == 0
                        ? "جميع العقود بخير"
                        : (expiredContracts + expiringSoon) == 1
                            ? "عقد واحد يحتاج متابعة"
                            : (expiredContracts + expiringSoon) == 2
                                ? "عقدان يحتاجان متابعة"
                                : "${expiredContracts + expiringSoon} عقود تحتاج متابعة",
                    subtitle: (expiredContracts + expiringSoon) == 0
                        ? "لا توجد تنبيهات"
                        : "منتهية أو قريبة الانتهاء",
                    titleColor: (expiredContracts + expiringSoon) > 0
                        ? const Color(0xFFB45309)
                        : const Color(0xFF0369A1),
                  ),
                  // بطاقة الدفعات المتأخرة
                  _alertCard(
                    onTap: () => _go(const DuePaymentsPage()),
                    bgColor: overduePayments > 0
                        ? const Color(0xFFFEF2F2)
                        : const Color(0xFFDCFCE7),
                    borderColor: overduePayments > 0
                        ? const Color(0xFFFCA5A5)
                        : const Color(0xFF86EFAC),
                    icon: overduePayments > 0
                        ? Icons.error_rounded
                        : Icons.check_circle_rounded,
                    iconColor: overduePayments > 0
                        ? const Color(0xFFDC2626)
                        : const Color(0xFF16A34A),
                    title: overduePayments > 0
                        ? "${_arabicNum(overduePayments)} دفعات متأخرة"
                        : "جميع الدفعات مسددة",
                    subtitle: overduePayments > 0
                        ? "إجمالي المبلغ ${overdueAmount.toInt()} ريال"
                        : "",
                    titleColor: overduePayments > 0
                        ? const Color(0xFFDC2626)
                        : const Color(0xFF16A34A),
                  ),
                ]),
              ],
            ),
          ),
        );
      },
    );
  }

  // ─────────────────────────────────────────────
  //  صف/تكديس بطاقات التنبيهات — متجاوب:
  //  3 أعمدة على الشاشات العريضة، عمود واحد على الجوال
  // ─────────────────────────────────────────────
  Widget _alertsRow(List<Widget> cards) {
    return LayoutBuilder(builder: (context, constraints) {
      if (constraints.maxWidth >= 600) {
        const spacing = 8.0;
        return Row(
          children: [
            for (int i = 0; i < cards.length; i++) ...[
              if (i > 0) const SizedBox(width: spacing),
              Expanded(child: cards[i]),
            ],
          ],
        );
      }
      return Column(
        children: [
          for (int i = 0; i < cards.length; i++) ...[
            if (i > 0) const SizedBox(height: 8),
            cards[i],
          ],
        ],
      );
    });
  }

  String _arabicNum(int n) {
    const map = ['صفر', 'واحد', 'دفعتان', 'ثلاث', 'أربع', 'خمس'];
    if (n < map.length) return map[n];
    return n.toString();
  }

  Widget _alertCard({
    required Color bgColor,
    required Color borderColor,
    required IconData icon,
    required Color iconColor,
    required String title,
    required String subtitle,
    required Color titleColor,
    VoidCallback? onTap,
  }) {
    final card = Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: borderColor, width: 1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    color: titleColor,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 4),
              Icon(icon, color: iconColor, size: 18),
            ],
          ),
          if (subtitle.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              subtitle,
              style: const TextStyle(
                color: _AppColors.textSub,
                fontSize: 10.5,
              ),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ],
      ),
    );
    return _raised(
      radius: 12,
      depth: 4,
      edge: Color.alphaBlend(iconColor.withOpacity(0.50), _AppColors.whiteCard),
      child: onTap == null
          ? card
          : Material(
              color: Colors.transparent,
              child: InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: onTap,
                child: card,
              ),
            ),
    );
  }

  // ─────────────────────────────────────────────
  //  حالة فارغة – ثيم أبيض
  // ─────────────────────────────────────────────
  Widget _emptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          ScaleTransition(
            scale: _pulseAnimation,
            child: Container(
              padding: EdgeInsets.all(Responsive.padding(context,
                  small: 28, medium: 32, large: 36)),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: _AppColors.goldPrimary.withOpacity(0.10),
                border: Border.all(
                    color: _AppColors.goldPrimary.withOpacity(0.30),
                    width: 1.5),
              ),
              child: Icon(
                Icons.home_work_outlined,
                color: _AppColors.goldPrimary,
                size: Responsive.iconSize(context,
                    small: 70, medium: 90, large: 110),
              ),
            ),
          ),
          const SizedBox(height: 24),
          Text(
            "لا توجد عقارات حالياً",
            style: TextStyle(
              color: _AppColors.textDark,
              fontSize: Responsive.fontSize(
                  context, Responsive.isTablet(context) ? 26 : 22),
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            "ابدأ بإضافة أول عقار لك",
            style: TextStyle(
                color: _AppColors.textSub,
                fontSize: 14,
                fontWeight: FontWeight.w500),
          ),
          const SizedBox(height: 28),
          GestureDetector(
            onTap: () => Navigator.push(context,
                MaterialPageRoute(builder: (_) => const AddPropertyPage())),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 14),
              decoration: BoxDecoration(
                color: _AppColors.goldPrimary,
                borderRadius: BorderRadius.circular(16),
                boxShadow: [
                  BoxShadow(
                    color: _AppColors.goldPrimary.withOpacity(0.40),
                    blurRadius: 18,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              child: const Text(
                "إضافة عقار الآن",
                style: TextStyle(
                  color: _AppColors.goldText,
                  fontWeight: FontWeight.w800,
                  fontSize: 15,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
