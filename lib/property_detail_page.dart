import 'dart:ui' as ui;

import 'package:app_apple/edit_apartment_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show RenderRepaintBoundary;
import 'package:share_plus/share_plus.dart';
import 'package:flutter/services.dart' show Clipboard, ClipboardData;
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:hijri/hijri_calendar.dart';
import 'package:url_launcher/url_launcher.dart';
import 'add_apartment_for_property_page.dart';
import 'apartment_detail_page.dart';
import 'add_contract_page.dart';
import 'widgets/app_motion.dart';

// ─── ألوان الثيم الأبيض والذهبي ──────────────
class _C {
  static const goldPrimary = Color(0xFFCB9F2B);
  static const navyIcon = Color.fromARGB(255, 8, 5, 101);
  // ignore: unused_field
  static const goldDark = Color(0xFF8A6A10);
  static const goldText = Color(0xFF7A5500); // نص فوق خلفية ذهبية

  static const whiteBg = Color(0xFFF5F5F5);
  static const whiteCard = Color(0xFFFFFFFF);
  static const surfaceGray = Color(0xFFF0F0F0);
  static const borderGray = Color(0xFFE0E0E0);

  static const textDark = Color(0xFF111111);
  static const textBody = Color(0xFF444444);
  static const textSub = Color(0xFF777777);

  static const greenAccent = Color(0xFF16A34A);
  static const redAccent = Color(0xFFDC2626);
  static const orangeAccent = Color(0xFFEA580C);
  static const blueAccent = Color(0xFF2563EB);
  static const yellowAccent = Color(0xFFCA8A04); // دفعة قريبة

  // خلفيات الكروت حسب الحالة
  static const overdueBg = Color(0xFFFEE2E2); // أحمر فاتح
  static const dueSoonBg = Color(0xFFFEF9C3); // أصفر فاتح
}

// ─── عداد الأيام (متبقي / متأخر) ────────────
class _DueInfo {
  const _DueInfo(this.days, this.overdue, this.caption, this.dateText,
      {this.amount});
  final int days;
  final bool overdue;
  final String caption; // الدفعة القادمة / نهاية العقد
  final String dateText; // التاريخ للعرض
  final double? amount; // مبلغ الدفعة
  bool get isInstallment => caption == 'الدفعة القادمة';
}

// ─── نغمة الكارت (لون + نص + أيقونة الحالة) ──
class _Tone {
  const _Tone(this.color, this.label, this.icon);
  final Color color;
  final String label;
  final IconData icon;
}

class PropertyDetailPage extends StatefulWidget {
  final String propertyId;
  final String propertyName;

  const PropertyDetailPage({
    super.key,
    required this.propertyId,
    required this.propertyName,
    required Map<String, dynamic> data,
  });

  @override
  State<PropertyDetailPage> createState() => _PropertyDetailPageState();
}

class _PropertyDetailPageState extends State<PropertyDetailPage>
    with SingleTickerProviderStateMixin {
  String get _userId => FirebaseAuth.instance.currentUser?.uid ?? '';

  // ── التقاط صورة الكرت ──
  final Map<String, GlobalKey> _cardKeys = {};
  GlobalKey _cardKey(String apartmentId) =>
      _cardKeys.putIfAbsent(apartmentId, () => GlobalKey());

  /// الكرت الجاري تصويره: تُعطى خلفيته لوناً ثابتاً أثناء الالتقاط فقط
  /// (ValueNotifier بدل setState حتى لا تُعاد قراءة البيانات من Firestore)
  final ValueNotifier<String?> _capturingId = ValueNotifier(null);
  bool _sharing = false;

  late AnimationController _animController;
  late Animation<double> _fadeAnim;
  late Animation<Offset> _slideAnim;

  @override
  void initState() {
    super.initState();
    _animController = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 800));
    _fadeAnim =
        CurvedAnimation(parent: _animController, curve: Curves.easeInOut);
    _slideAnim = Tween<Offset>(begin: const Offset(0, 0.06), end: Offset.zero)
        .animate(CurvedAnimation(
            parent: _animController, curve: Curves.easeOutCubic));
    _animController.forward();
  }

  Future<double> _getTotalRent() async {
    double total = 0;

    final apartments = await FirebaseFirestore.instance
        .collection('apartments')
        .where('propertyId', isEqualTo: widget.propertyId)
        .where('userId', isEqualTo: _userId)
        .get();

    final apartmentIds = apartments.docs.map((e) => e.id).toSet();

    final contracts = await FirebaseFirestore.instance
        .collection('contracts')
        .where('userId', isEqualTo: _userId)
        .get();

    for (final doc in contracts.docs) {
      final data = doc.data();

      if (apartmentIds.contains(data['apartmentId'])) {
        total += double.tryParse(data['rentAmount'].toString()) ?? 0;
      }
    }

    return total;
  }

  @override
  void dispose() {
    _animController.dispose();
    _capturingId.dispose();
    super.dispose();
  }

  DateTime? parseDate(String dateStr) {
    try {
      if (dateStr.contains('/')) {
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

        return DateTime(g.year, g.month, g.day);
      }

      return DateTime.parse(dateStr);
    } catch (_) {
      return null;
    }
  }

  // ─── حالة العقد ───────────────────────────
  Map<String, dynamic> _getContractStatus(Map<String, dynamic>? contract) {
    if (contract == null) {
      return {
        'text': 'شاغرة',
        'color': _C.textSub,
        'icon': Icons.home_outlined
      };
    }
    try {
      final endDateStr = contract['endDate']?.toString() ?? '';
      if (endDateStr.isEmpty) {
        return {
          'text': 'نشط',
          'color': _C.greenAccent,
          'icon': Icons.check_circle_rounded
        };
      }
      final endDate = parseDate(endDateStr);

      if (endDate == null) {
        return {
          'text': ' نشط ',
          'color': _C.greenAccent,
          'icon': Icons.check_circle_rounded
        };
      }

      final diff = endDate.difference(DateTime.now()).inDays;
      if (diff < 0)
        return {
          'text': 'العقد منتهي ',
          'color': _C.redAccent,
          'icon': Icons.cancel_rounded
        };
      if (diff <= 30)
        return {
          'text': 'ينتهي خلال $diff يوم',
          'color': _C.orangeAccent,
          'icon': Icons.warning_amber_rounded
        };
      return {
        'text': 'نشط',
        'color': _C.greenAccent,
        'icon': Icons.check_circle_rounded
      };
    } catch (_) {
      return {
        'text': 'نشط',
        'color': _C.greenAccent,
        'icon': Icons.check_circle_rounded
      };
    }
  }

  // ─── حذف الشقة ────────────────────────────
  // ignore: unused_element
  Future<void> _deleteApartment(String apartmentId, String aptNum) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: _C.whiteCard,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: Row(
          textDirection: TextDirection.rtl,
          children: [
            Container(
              padding: const EdgeInsets.all(7),
              decoration: BoxDecoration(
                color: _C.redAccent.withOpacity(0.10),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(Icons.warning_amber_rounded,
                  color: _C.redAccent, size: 20),
            ),
            const SizedBox(width: 10),
            const Text("تأكيد الحذف",
                style:
                    TextStyle(color: _C.textDark, fontWeight: FontWeight.bold)),
          ],
        ),
        content: Text("هل أنت متأكد من حذف الشقة رقم $aptNum ؟",
            style: const TextStyle(color: _C.textBody)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text("إلغاء",
                style: TextStyle(
                    color: _C.goldPrimary, fontWeight: FontWeight.w700)),
          ),
          GestureDetector(
            onTap: () => Navigator.pop(context, true),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 9),
              decoration: BoxDecoration(
                  color: _C.redAccent, borderRadius: BorderRadius.circular(12)),
              child: const Text("حذف",
                  style: TextStyle(
                      color: Colors.white, fontWeight: FontWeight.w700)),
            ),
          ),
        ],
      ),
    );
    if (confirm != true) return;
    try {
      final contracts = await FirebaseFirestore.instance
          .collection('contracts')
          .where('apartmentId', isEqualTo: apartmentId)
          .get();
      for (var c in contracts.docs) await c.reference.delete();
      await FirebaseFirestore.instance
          .collection('apartments')
          .doc(apartmentId)
          .delete();
      if (mounted) _showSnack("تم حذف الشقة وجميع عقودها", _C.orangeAccent);
    } catch (e) {
      if (mounted) _showSnack("خطأ في الحذف: $e", _C.redAccent);
    }
  }

  Future<Map<String, dynamic>?> _getLatestContract(String apartmentId) async {
    try {
      final snap = await FirebaseFirestore.instance
          .collection('contracts')
          .where('apartmentId', isEqualTo: apartmentId)
          .where('userId', isEqualTo: _userId)
          .orderBy('createdAt', descending: true)
          .limit(1)
          .get();
      if (snap.docs.isNotEmpty) {
        return Map<String, dynamic>.from(
            // ignore: unnecessary_cast
            snap.docs.first.data() as Map<String, dynamic>);
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  // ─── عداد الأيام + الإيجار + واتساب ─────────
  _DueInfo? _dueFor(Map<String, dynamic>? contract) {
    if (contract == null) return null;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);

    DateTime? nearest;
    String nearestRaw = '';
    double? nearestAmount;
    final installments = contract['installments'];
    if (installments is List) {
      for (final inst in installments) {
        if (inst is! Map || inst['isPaid'] == true) continue;
        final dt = parseDate(inst['dueDate']?.toString() ?? '');
        if (dt == null) continue;
        if (nearest == null || dt.isBefore(nearest)) {
          nearest = dt;
          nearestRaw = inst['dueDate']?.toString() ?? '';
          nearestAmount = double.tryParse(
              '${inst['amount'] ?? inst['value'] ?? inst['installmentAmount'] ?? ''}');
        }
      }
    }
    if (nearest != null) {
      final d = DateTime(nearest.year, nearest.month, nearest.day);
      final diff = d.difference(today).inDays;
      if (nearestAmount == null &&
          installments is List &&
          installments.isNotEmpty) {
        final rent = double.tryParse('${contract['rentAmount'] ?? ''}');
        if (rent != null) nearestAmount = rent / installments.length;
      }
      return _DueInfo(
          diff.abs(), diff < 0, 'الدفعة القادمة', _fmtDate(nearestRaw, d),
          amount: nearestAmount);
    }

    final endRaw = contract['endDate']?.toString() ?? '';
    final end = parseDate(endRaw);
    if (end != null) {
      final d = DateTime(end.year, end.month, end.day);
      final diff = d.difference(today).inDays;
      return _DueInfo(diff.abs(), diff < 0, 'نهاية العقد', _fmtDate(endRaw, d));
    }
    return null;
  }

  /// هجري كما هو مخزن + (هـ)، ميلادي بصيغة يوم/شهر/سنة
  String _fmtDate(String raw, DateTime dt) {
    if (raw.contains('/')) return '$raw هـ';
    String two(int n) => n.toString().padLeft(2, '0');
    return '${two(dt.day)}/${two(dt.month)}/${dt.year} م';
  }

  String _money(double v) {
    final str = v.toStringAsFixed(v % 1 == 0 ? 0 : 2);
    final parts = str.split('.');
    final intPart =
        parts[0].replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (m) => ',');
    return parts.length > 1 ? '$intPart.${parts[1]}' : intPart;
  }

  String _rentAmount(Map<String, dynamic> apt, Map<String, dynamic>? c) {
    final v = double.tryParse(
        '${c?['rentAmount'] ?? apt['rent'] ?? apt['rentAmount'] ?? ''}'
            .replaceAll(',', ''));
    if (v == null || v == 0) return '-';
    return '${_money(v)} ر.س';
  }

  String _rentType(Map<String, dynamic>? c) {
    if (c == null) return '-';
    final raw = (c['rentType'] ??
            c['paymentType'] ??
            c['paymentFrequency'] ??
            c['paymentMethod'] ??
            c['paymentPeriod'] ??
            '')
        .toString()
        .trim();
    const map = {
      'monthly': 'شهري',
      'quarterly': 'ربع سنوي',
      'semiannual': 'نصف سنوي',
      'semi-annual': 'نصف سنوي',
      'semi_annual': 'نصف سنوي',
      'halfyearly': 'نصف سنوي',
      'annual': 'سنوي',
      'annually': 'سنوي',
      'yearly': 'سنوي',
    };
    if (raw.isNotEmpty) return map[raw.toLowerCase()] ?? raw;

    final inst = c['installments'];
    final n = inst is List ? inst.length : 0;
    switch (n) {
      case 12:
        return 'شهري';
      case 4:
        return 'ربع سنوي';
      case 2:
        return 'نصف سنوي';
      case 1:
        return 'سنوي';
      default:
        return n > 0 ? '$n دفعات' : '-';
    }
  }

  String _whatsAppMessage(String aptNum, _DueInfo? d, String contractNo) {
    final ref =
        contractNo.isNotEmpty ? 'للعقد رقم $contractNo' : 'لشقة رقم $aptNum';
    if (d == null || !d.isInstallment) {
      return contractNo.isNotEmpty
          ? 'عزيزي المستأجر، بخصوص العقد رقم $contractNo'
          : 'عزيزي المستأجر، بخصوص شقة رقم $aptNum';
    }
    final amount = d.amount == null ? '-' : '${_money(d.amount!)} ريال';
    if (d.overdue || d.days == 0) {
      return 'عزيزي المستأجر، هناك دفعة مستحقة عليك $ref '
          'بتاريخ ${d.dateText} مبلغ الدفعة $amount، نرجو السداد.';
    }
    if (d.days < 20) {
      return 'عزيزي المستأجر، هناك دفعة $ref قربت على استحقاقها '
          'بتاريخ ${d.dateText} مبلغ الدفعة $amount.';
    }
    return 'عزيزي المستأجر، هناك دفعة $ref بتاريخ ${d.dateText} '
        'ومبلغ الدفعة $amount، نرجو الانتباه لذلك.';
  }

  void _copyContractNo(String no) {
    Clipboard.setData(ClipboardData(text: no));
    _showSnack('تم نسخ رقم العقد $no', _C.greenAccent);
  }

  void _copyMeterNo(String no) {
    Clipboard.setData(ClipboardData(text: no));
    _showSnack('تم نسخ رقم العداد $no', _C.greenAccent);
  }

  // ── شارة رقم العقد (اضغط للنسخ) ──
  Widget _contractBadge(String no) {
    // نفس تصميم شريط عداد الكهرباء: عنوان صغير + رقم كبير بسطر مستقل
    return Material(
      color: Color.alphaBlend(_C.goldPrimary.withOpacity(0.10), _C.whiteCard),
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => _copyContractNo(no),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: _C.goldPrimary.withOpacity(0.45)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                textDirection: TextDirection.rtl,
                children: [
                  const Icon(Icons.description_rounded,
                      size: 17, color: _C.goldPrimary),
                  const SizedBox(width: 6),
                  const Text('رقم العقد',
                      style: TextStyle(
                          fontSize: 12.5,
                          color: _C.textSub,
                          fontWeight: FontWeight.w700)),
                  const Spacer(),
                  Icon(Icons.copy_rounded,
                      size: 16, color: _C.navyIcon.withOpacity(0.55)),
                ],
              ),
              const SizedBox(height: 4),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  no,
                  textDirection: TextDirection.ltr,
                  style: const TextStyle(
                    color: _C.textDark,
                    fontSize: 24,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 2,
                    height: 1.2,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _openWhatsApp(
      String phone, String aptNum, _DueInfo? due, String contractNo) async {
    var digits = phone.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.startsWith('00')) digits = digits.substring(2);
    if (digits.startsWith('05') && digits.length == 10) {
      digits = '966${digits.substring(1)}';
    } else if (digits.startsWith('5') && digits.length == 9) {
      digits = '966$digits';
    }
    if (digits.isEmpty) {
      _showSnack('لا يوجد رقم جوال للمستأجر', _C.redAccent);
      return;
    }
    final msg = Uri.encodeComponent(_whatsAppMessage(aptNum, due, contractNo));
    final uri = Uri.parse('https://wa.me/$digits?text=$msg');
    final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!ok && mounted) _showSnack('تعذر فتح واتساب', _C.redAccent);
  }

  // ─── التقاط صورة الكرت ومشاركتها ─────────────
  // الجوال: نافذة المشاركة (واتساب، حفظ في الصور...)
  // الويب: مشاركة إن دعمها المتصفح، وإلا تنزيل الصورة مباشرة
  Future<void> _shareCardImage(String apartmentId, String aptNum) async {
    if (_sharing) return;
    _sharing = true;
    try {
      _capturingId.value = apartmentId;
      await WidgetsBinding.instance.endOfFrame;

      final ctx = _cardKeys[apartmentId]?.currentContext;
      final boundary = ctx?.findRenderObject();
      if (boundary is! RenderRepaintBoundary) {
        throw Exception('الكرت غير ظاهر على الشاشة');
      }

      final ratio = MediaQuery.of(context).devicePixelRatio.clamp(2.0, 3.0);
      final image = await boundary.toImage(pixelRatio: ratio);
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      if (data == null) throw Exception('تعذر إنشاء الصورة');

      // موضع الكرت (مطلوب لنافذة المشاركة على الآيباد)
      final box = ctx!.findRenderObject() as RenderBox;
      final origin = box.localToGlobal(Offset.zero) & box.size;

      final name = 'apartment_${aptNum.isEmpty ? apartmentId : aptNum}_'
          '${DateTime.now().millisecondsSinceEpoch}.png';

      await SharePlus.instance.share(ShareParams(
        files: [
          XFile.fromData(data.buffer.asUint8List(),
              mimeType: 'image/png', name: name),
        ],
        fileNameOverrides: [name],
        text: '${widget.propertyName} - شقة رقم $aptNum',
        sharePositionOrigin: origin,
      ));
    } catch (e) {
      if (mounted) _showSnack('تعذر التقاط الصورة: $e', _C.redAccent);
    } finally {
      _capturingId.value = null;
      _sharing = false;
    }
  }

  void _showSnack(String msg, Color color) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(msg,
          style: const TextStyle(
              color: Colors.white, fontWeight: FontWeight.w600)),
      backgroundColor: color,
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      margin: const EdgeInsets.all(16),
    ));
  }

  // ── عدد أعمدة الشبكة حسب عرض الشاشة ──
  int _crossAxisCount(double width) {
    if (width >= 1000) return 3;
    if (width >= 680) return 2;
    return 1;
  }

  // ══════════════════════════════════════════
  //  build
  // ══════════════════════════════════════════
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _C.whiteBg,
      body: FadeTransition(
        opacity: _fadeAnim,
        child: SafeArea(
          child: Column(
            children: [
              // ── AppBar ──
              _buildAppBar(),
              Expanded(
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 1300),
                    child: Column(
                      children: [
                        FutureBuilder<double>(
                          future: _getTotalRent(),
                          builder: (context, snapshot) {
                            final total = snapshot.data ?? 0;

                            return Container(
                              margin: const EdgeInsets.fromLTRB(18, 16, 18, 2),
                              padding: const EdgeInsets.all(14),
                              decoration: BoxDecoration(
                                color: _C.whiteCard,
                                borderRadius: BorderRadius.circular(18),
                                border: Border.all(color: _C.borderGray),
                                boxShadow: [
                                  BoxShadow(
                                      color: Colors.black.withOpacity(0.05),
                                      blurRadius: 14,
                                      offset: const Offset(0, 5)),
                                ],
                              ),
                              child: Row(
                                textDirection: TextDirection.rtl,
                                children: [
                                  Container(
                                    width: 44,
                                    height: 44,
                                    decoration: BoxDecoration(
                                      color: _C.goldPrimary.withOpacity(0.12),
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: const Icon(Icons.payments_rounded,
                                        color: _C.goldDark, size: 22),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.end,
                                      children: [
                                        const Text('إجمالي إيجارات العقار',
                                            style: TextStyle(
                                                color: _C.textSub,
                                                fontSize: 12,
                                                fontWeight: FontWeight.w600)),
                                        const SizedBox(height: 2),
                                        Text(
                                          snapshot.hasData
                                              ? '${_money(total)} ر.س'
                                              : '...',
                                          textDirection: TextDirection.rtl,
                                          style: const TextStyle(
                                              color: _C.textDark,
                                              fontSize: 20,
                                              fontWeight: FontWeight.w900),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            );
                          },
                        ),

                        // ── قائمة الشقق ──
                        Expanded(
                          child: StreamBuilder<QuerySnapshot>(
                            stream: FirebaseFirestore.instance
                                .collection('apartments')
                                .where('propertyId',
                                    isEqualTo: widget.propertyId)
                                .where('userId', isEqualTo: _userId)
                                .orderBy('apartmentNumber')
                                .snapshots(),
                            builder: (context, snapshot) {
                              if (!snapshot.hasData) {
                                return const Center(
                                    child: CircularProgressIndicator(
                                        color: _C.goldPrimary,
                                        strokeWidth: 2.5));
                              }
                              final docs = snapshot.data!.docs;
                              if (docs.isEmpty) return _buildEmptyState();

                              return SlideTransition(
                                position: _slideAnim,
                                child: SingleChildScrollView(
                                  // مسافة سفلية حتى لا يغطي زر "إضافة شقة" آخر كرت
                                  padding: const EdgeInsets.fromLTRB(
                                      18, 14, 18, 110),
                                  child: LayoutBuilder(
                                    builder: (context, gridConstraints) {
                                      final crossAxisCount = _crossAxisCount(
                                          gridConstraints.maxWidth);
                                      const spacing = 16.0;
                                      final itemWidth = crossAxisCount == 1
                                          ? gridConstraints.maxWidth
                                          : (gridConstraints.maxWidth -
                                                  spacing *
                                                      (crossAxisCount - 1)) /
                                              crossAxisCount;

                                      return Wrap(
                                        spacing: spacing,
                                        runSpacing: spacing,
                                        textDirection: TextDirection.rtl,
                                        children: docs.map((aptDoc) {
                                          final aptData = aptDoc.data()
                                              as Map<String, dynamic>;

                                          return SizedBox(
                                            width: itemWidth,
                                            child: FutureBuilder<
                                                Map<String, dynamic>?>(
                                              future:
                                                  _getLatestContract(aptDoc.id),
                                              builder: (context, contractSnap) {
                                                final contract =
                                                    contractSnap.data;
                                                final hasTenant = contract !=
                                                        null &&
                                                    ((contract['tenantName'] ??
                                                                '')
                                                            .toString()
                                                            .isNotEmpty ||
                                                        (contract['phone'] ??
                                                                '')
                                                            .toString()
                                                            .isNotEmpty);
                                                final tenantText = contract !=
                                                        null
                                                    ? "${contract['tenantName'] ?? ''} - ${contract['phone'] ?? ''}"
                                                    : "";

                                                return FadeSlideIn(
                                                  id: aptDoc.id,
                                                  index: docs.indexOf(aptDoc),
                                                  child: _buildApartmentCard(
                                                    apartmentId: aptDoc.id,
                                                    apartmentData: aptData,
                                                    hasTenant: hasTenant,
                                                    tenantText: tenantText,
                                                    contractStatus:
                                                        _getContractStatus(
                                                            contract),
                                                    contract: contract,
                                                  ),
                                                );
                                              },
                                            ),
                                          );
                                        }).toList(),
                                      );
                                    },
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),

      // ── FAB ──
      floatingActionButton: Container(
        decoration: BoxDecoration(
          color: _C.goldPrimary,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
                color: _C.goldPrimary.withOpacity(0.40),
                blurRadius: 18,
                offset: const Offset(0, 6))
          ],
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(
                  builder: (_) => AddApartmentForPropertyPage(
                      propertyId: widget.propertyId)),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: const [
                  Icon(Icons.add_rounded,
                      color: Color.fromARGB(255, 110, 4, 121), size: 22),
                  SizedBox(width: 8),
                  Text("إضافة شقة",
                      style:
                          TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  // ══════════════════════════════════════════
  //  AppBar أبيض
  // ══════════════════════════════════════════
  Widget _buildAppBar() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: _C.whiteCard,
        border: const Border(
          bottom: BorderSide(color: _C.borderGray, width: 1),
        ),
        boxShadow: [
          BoxShadow(
              color: Colors.black.withOpacity(0.06),
              blurRadius: 10,
              offset: const Offset(0, 3))
        ],
      ),
      child: Row(
        textDirection: TextDirection.rtl,
        children: [
          // زر الرجوع
          GestureDetector(
            onTap: () => Navigator.pop(context),
            child: Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: _C.surfaceGray,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: _C.borderGray),
              ),
              child: const Icon(Icons.arrow_back_ios_new_rounded,
                  color: _C.textBody, size: 17),
            ),
          ),
          const SizedBox(width: 14),

          // العنوان
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                const Text(
                  "العقار",
                  style: TextStyle(
                      color: _C.textSub,
                      fontSize: 12,
                      fontWeight: FontWeight.w500),
                ),
                Text(
                  widget.propertyName,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                      color: _C.textDark,
                      fontSize: 20,
                      fontWeight: FontWeight.w800),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),

          // شعار
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: _C.goldPrimary,
              borderRadius: BorderRadius.circular(12),
              boxShadow: [
                BoxShadow(
                    color: _C.goldPrimary.withOpacity(0.35), blurRadius: 12)
              ],
            ),
            child: const Icon(Icons.home_work_rounded,
                color: _C.goldText, size: 21),
          ),
        ],
      ),
    );
  }

  // ══════════════════════════════════════════
  //  بطاقة الشقة – تصميم جديد
  //  شريط حالة ← رأس (رقم + مستأجر + حالة) ← لوحة الدفعة ← معلومات ← عداد ← أزرار
  // ══════════════════════════════════════════

  /// لون/نص حالة الكارت: متأخر > قريب > حالة العقد > شاغرة
  _Tone _cardTone(Map<String, dynamic>? contract, bool hasTenant,
      Map<String, dynamic> contractStatus) {
    if (!hasTenant) {
      return const _Tone(_C.textSub, 'شاغرة', Icons.person_off_outlined);
    }
    bool hasOverdue = false;
    bool hasDueSoon = false;
    final now = DateTime.now();
    final installments = contract?['installments'];
    if (installments is List) {
      for (final inst in installments) {
        if (inst is! Map || inst['isPaid'] == true) continue;
        final dt = parseDate(inst['dueDate']?.toString() ?? '');
        if (dt == null) continue;
        if (!dt.isAfter(now)) {
          hasOverdue = true;
        } else if (dt.difference(now).inDays <= 20) {
          hasDueSoon = true;
        }
      }
    }
    if (hasOverdue) {
      return const _Tone(_C.redAccent, 'دفعة متأخرة', Icons.error_rounded);
    }
    if (hasDueSoon) {
      return const _Tone(_C.yellowAccent, 'دفعة قريبة', Icons.schedule_rounded);
    }
    return _Tone(
      contractStatus['color'] as Color,
      (contractStatus['text'] as String).trim(),
      contractStatus['icon'] as IconData,
    );
  }

  Widget _buildApartmentCard({
    required String apartmentId,
    required Map<String, dynamic> apartmentData,
    required bool hasTenant,
    required String tenantText,
    required Map<String, dynamic> contractStatus,
    Map<String, dynamic>? contract,
  }) {
    final aptNum = apartmentData['apartmentNumber']?.toString() ?? '';
    final due = _dueFor(contract);
    final phone = (contract?['phone'] ?? '').toString().trim();
    final tenantName = (contract?['tenantName'] ?? '').toString().trim();
    final contractNo = (contract?['contractNumber'] ?? '').toString().trim();
    final meterNo =
        (apartmentData['electricityMeterNumber'] ?? '').toString().trim();
    final compact = MediaQuery.of(context).size.width < 600;
    final tone = _cardTone(contract, hasTenant, contractStatus);
    final isNeutral = !hasTenant;
    // لون الكارت كامل حسب الحالة (الشاغرة تبقى بيضاء)
    final cardBg = isNeutral
        ? _C.whiteCard
        : tone.color == _C.redAccent
            ? _C.overdueBg
            : tone.color == _C.yellowAccent
                ? _C.dueSoonBg
                : Color.alphaBlend(tone.color.withOpacity(0.10), _C.whiteCard);

    final rent = _rentAmount(apartmentData, contract);
    final rentType = hasTenant ? _rentType(contract) : '-';
    final tiles = <Widget>[
      if (rent != '-') _infoTile(Icons.payments_rounded, 'الإيجار', rent),
      if (rentType != '-')
        _infoTile(Icons.event_repeat_rounded, 'نوع الدفع', rentType),
    ];

    return AnimatedContainer(
      duration: const Duration(milliseconds: 300),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: isNeutral ? _C.borderGray : tone.color.withOpacity(0.45),
          width: isNeutral ? 1 : 1.3,
        ),
        boxShadow: [
          BoxShadow(
              color: (isNeutral ? Colors.black : tone.color)
                  .withOpacity(isNeutral ? 0.06 : 0.10),
              blurRadius: 18,
              offset: const Offset(0, 6)),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            splashColor: _C.goldPrimary.withOpacity(0.07),
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => ApartmentDetailPage(
                    apartmentId: apartmentId, apartmentNumber: aptNum),
              ),
            ),
            child: Directionality(
              textDirection: TextDirection.rtl,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // ── الجزء الذي يظهر في الصورة (بدون شريط الأزرار) ──
                  RepaintBoundary(
                    key: _cardKey(apartmentId),
                    child: ValueListenableBuilder<String?>(
                      valueListenable: _capturingId,
                      builder: (context, capturing, child) => Container(
                        // شفاف عادةً (حتى يظهر تأثير الضغط) ولون الكرت أثناء التصوير
                        color: capturing == apartmentId ? cardBg : null,
                        child: child,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          // ── شريط الحالة العلوي ──
                          Container(height: 4, color: tone.color),

                          Padding(
                            padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                // ── الرأس ──
                                Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    _aptBadge(aptNum, compact),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            hasTenant
                                                ? (tenantName.isEmpty
                                                    ? 'مستأجر'
                                                    : tenantName)
                                                : 'شقة شاغرة',
                                            maxLines: 2,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                                color: hasTenant
                                                    ? _C.textDark
                                                    : _C.textSub,
                                                fontSize: 16,
                                                fontWeight: FontWeight.w800,
                                                height: 1.3),
                                          ),
                                          const SizedBox(height: 3),
                                          if (hasTenant && phone.isNotEmpty)
                                            Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                const Icon(Icons.phone_rounded,
                                                    size: 13,
                                                    color: _C.textSub),
                                                const SizedBox(width: 4),
                                                Text(
                                                  phone,
                                                  textDirection:
                                                      TextDirection.ltr,
                                                  style: const TextStyle(
                                                      color: _C.textSub,
                                                      fontSize: 12.5,
                                                      fontWeight:
                                                          FontWeight.w600),
                                                ),
                                              ],
                                            )
                                          else
                                            Text(
                                              hasTenant
                                                  ? 'لا يوجد رقم جوال'
                                                  : 'جاهزة للتأجير',
                                              style: const TextStyle(
                                                  color: _C.textSub,
                                                  fontSize: 12.5,
                                                  fontWeight: FontWeight.w600),
                                            ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    _statusPill(tone),
                                  ],
                                ),

                                // ── رقم العقد بعرض كامل ──
                                if (contractNo.isNotEmpty) ...[
                                  const SizedBox(height: 12),
                                  _contractBadge(contractNo),
                                ],

                                // ── لوحة الدفعة / نهاية العقد ──
                                if (hasTenant && due != null) ...[
                                  const SizedBox(height: 12),
                                  _duePanel(due),
                                ],

                                // ── الإيجار + نوع الدفع ──
                                if (tiles.isNotEmpty) ...[
                                  const SizedBox(height: 10),
                                  Row(
                                    children: [
                                      Expanded(child: tiles.first),
                                      if (tiles.length > 1) ...[
                                        const SizedBox(width: 8),
                                        Expanded(child: tiles[1]),
                                      ],
                                    ],
                                  ),
                                ],

                                // ── عداد الكهرباء ──
                                if (meterNo.isNotEmpty) ...[
                                  const SizedBox(height: 10),
                                  _meterStrip(meterNo),
                                ],
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  // ── شريط الأزرار (خارج الصورة) ──
                  Padding(
                    padding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Container(
                          height: 1,
                          margin: const EdgeInsets.only(bottom: 12),
                          color: isNeutral
                              ? _C.borderGray
                              : tone.color.withOpacity(0.20),
                        ),
                        _actionBar(
                          hasTenant: hasTenant,
                          phone: phone,
                          apartmentId: apartmentId,
                          apartmentData: apartmentData,
                          aptNum: aptNum,
                          due: due,
                          contractNo: contractNo,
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
  }

  // ── شارة رقم الشقة ──────────────────────────
  Widget _aptBadge(String aptNum, bool compact) {
    final size = compact ? 54.0 : 62.0;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
          colors: [Color(0xFFE6C463), _C.goldPrimary],
        ),
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
              color: _C.goldPrimary.withOpacity(0.30),
              blurRadius: 10,
              offset: const Offset(0, 4)),
        ],
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text('شقة',
              style: TextStyle(
                  color: _C.navyIcon.withOpacity(0.75),
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  height: 1.1)),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                aptNum,
                style: TextStyle(
                    color: _C.navyIcon,
                    fontSize: compact ? 20 : 23,
                    fontWeight: FontWeight.w900,
                    height: 1.15),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ── شارة الحالة ────────────────────────────
  Widget _statusPill(_Tone tone) {
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 118),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
        decoration: BoxDecoration(
          color: tone.color.withOpacity(0.10),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: tone.color.withOpacity(0.25)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(tone.icon, color: tone.color, size: 13),
            const SizedBox(width: 4),
            Flexible(
              child: Text(
                tone.label,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                    color: tone.color,
                    fontWeight: FontWeight.w800,
                    fontSize: 11.5,
                    height: 1.2),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ── لون عداد الأيام ────────────────────────
  Color _dueColor(_DueInfo d) => d.overdue
      ? _C.redAccent
      : d.days == 0
          ? _C.orangeAccent
          : d.days < 20
              ? _C.goldDark
              : _C.greenAccent;

  // ── لوحة الدفعة القادمة / نهاية العقد ─────────
  Widget _duePanel(_DueInfo d) {
    final c = _dueColor(d);
    final hasAmount = d.isInstallment && d.amount != null;
    final label = d.overdue
        ? 'متأخر'
        : d.days == 0
            ? 'مستحق'
            : 'متبقي';

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Color.alphaBlend(c.withOpacity(0.06), _C.whiteCard),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: c.withOpacity(0.22)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(d.caption,
                    style: const TextStyle(
                        fontSize: 11.5,
                        color: _C.textSub,
                        fontWeight: FontWeight.w700)),
                const SizedBox(height: 4),
                if (hasAmount) ...[
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: AlignmentDirectional.centerStart,
                    child: Text(
                      '${_money(d.amount!)} ر.س',
                      style: const TextStyle(
                          fontSize: 20,
                          color: _C.textDark,
                          fontWeight: FontWeight.w900,
                          height: 1.2),
                    ),
                  ),
                  const SizedBox(height: 3),
                ],
                Row(
                  children: [
                    const Icon(Icons.event_rounded,
                        size: 13, color: _C.textSub),
                    const SizedBox(width: 4),
                    Flexible(
                      child: Text(
                        d.dateText,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            fontSize: hasAmount ? 12 : 15,
                            color: hasAmount ? _C.textBody : _C.textDark,
                            fontWeight:
                                hasAmount ? FontWeight.w600 : FontWeight.w800),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          // ── عداد الأيام ──
          Tooltip(
            message: d.caption,
            child: Container(
              width: 64,
              padding: const EdgeInsets.symmetric(vertical: 7, horizontal: 4),
              decoration: BoxDecoration(
                color: c,
                borderRadius: BorderRadius.circular(12),
                boxShadow: [
                  BoxShadow(
                      color: c.withOpacity(0.30),
                      blurRadius: 10,
                      offset: const Offset(0, 4)),
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(label,
                      style: const TextStyle(
                          color: Colors.white,
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700)),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      d.days == 0 ? 'اليوم' : '${d.days}',
                      style: TextStyle(
                          color: Colors.white,
                          fontSize: d.days == 0 ? 15 : 22,
                          fontWeight: FontWeight.w900,
                          height: 1.15),
                    ),
                  ),
                  if (d.days != 0)
                    const Text('يوم',
                        style: TextStyle(
                            color: Colors.white70,
                            fontSize: 10,
                            fontWeight: FontWeight.w600)),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ── مربع معلومة صغير ───────────────────────
  Widget _infoTile(IconData icon, String label, String value) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
      decoration: BoxDecoration(
        color: _C.whiteCard,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _C.borderGray.withOpacity(0.7)),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: _C.goldPrimary.withOpacity(0.12),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(icon, size: 14, color: _C.goldDark),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label,
                    style: const TextStyle(
                        fontSize: 10.5,
                        color: _C.textSub,
                        fontWeight: FontWeight.w600)),
                const SizedBox(height: 1),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: AlignmentDirectional.centerStart,
                  child: Text(value,
                      style: const TextStyle(
                          fontSize: 13.5,
                          color: _C.textDark,
                          fontWeight: FontWeight.w800)),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ── شريط رقم عداد الكهرباء (اضغط للنسخ) ──
  Widget _meterStrip(String no) {
    return Material(
      color: Color.alphaBlend(_C.navyIcon.withOpacity(0.05), _C.whiteCard),
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => _copyMeterNo(no),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: _C.navyIcon.withOpacity(0.22)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                textDirection: TextDirection.rtl,
                children: [
                  const Icon(Icons.electric_meter_rounded,
                      size: 17, color: _C.goldPrimary),
                  const SizedBox(width: 6),
                  const Text('رقم عداد الكهرباء',
                      style: TextStyle(
                          fontSize: 12.5,
                          color: _C.textSub,
                          fontWeight: FontWeight.w700)),
                  const Spacer(),
                  Icon(Icons.copy_rounded,
                      size: 16, color: _C.navyIcon.withOpacity(0.55)),
                ],
              ),
              const SizedBox(height: 4),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  no,
                  textDirection: TextDirection.ltr,
                  style: const TextStyle(
                    color: _C.navyIcon,
                    fontSize: 24,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 2,
                    height: 1.2,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ── شريط الأزرار السفلي ────────────────────
  Widget _actionBar({
    required bool hasTenant,
    required String phone,
    required String apartmentId,
    required Map<String, dynamic> apartmentData,
    required String aptNum,
    required _DueInfo? due,
    required String contractNo,
  }) {
    Widget? primary;
    if (!hasTenant) {
      primary = _primaryBtn(
        icon: Icons.person_add_rounded,
        label: 'إضافة عقد',
        color: _C.greenAccent,
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(
              builder: (_) => AddContractPage(apartmentId: apartmentId)),
        ),
      );
    } else if (phone.isNotEmpty) {
      final reminder =
          due != null && due.isInstallment && (due.overdue || due.days < 20);
      primary = _primaryBtn(
        icon: Icons.chat_rounded,
        label: reminder ? 'تذكير بالدفعة' : 'مراسلة واتساب',
        color: const Color(0xFF128C7E),
        onTap: () => _openWhatsApp(phone, aptNum, due, contractNo),
      );
    }

    return Row(
      children: [
        if (primary != null) Expanded(child: primary) else const Spacer(),
        const SizedBox(width: 8),
        _actionBtn(
          icon: Icons.photo_camera_rounded,
          color: _C.navyIcon,
          tooltip: 'مشاركة الكرت كصورة',
          onTap: () => _shareCardImage(apartmentId, aptNum),
        ),
        const SizedBox(width: 8),
        _actionBtn(
          icon: Icons.edit_rounded,
          color: _C.blueAccent,
          tooltip: 'تعديل',
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => EditApartmentPage(
                  apartmentId: apartmentId, data: apartmentData),
            ),
          ),
        ),
        const SizedBox(width: 8),
        _actionBtn(
          icon: Icons.delete_outline_rounded,
          color: _C.redAccent,
          tooltip: 'حذف',
          onTap: () => _deleteApartment(apartmentId, aptNum),
        ),
      ],
    );
  }

  // ── زر رئيسي بنص ───────────────────────────
  Widget _primaryBtn({
    required IconData icon,
    required String label,
    required Color color,
    required VoidCallback onTap,
  }) {
    return Material(
      color: Color.alphaBlend(color.withOpacity(0.10), _C.whiteCard),
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Container(
          height: 40,
          padding: const EdgeInsets.symmetric(horizontal: 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: color.withOpacity(0.25)),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 18, color: color),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                      color: color, fontSize: 13, fontWeight: FontWeight.w800),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ── زر أيقونة ──────────────────────────────
  Widget _actionBtn({
    required IconData icon,
    required Color color,
    required VoidCallback onTap,
    String? tooltip,
  }) {
    final btn = Material(
      color: Color.alphaBlend(color.withOpacity(0.09), _C.whiteCard),
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: color.withOpacity(0.25)),
          ),
          child: Icon(icon, color: color, size: 19),
        ),
      ),
    );
    return tooltip == null ? btn : Tooltip(message: tooltip, child: btn);
  }

  // ══════════════════════════════════════════
  //  حالة فارغة – ثيم أبيض
  // ══════════════════════════════════════════
  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.all(28),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: _C.goldPrimary.withOpacity(0.10),
              border: Border.all(
                  color: _C.goldPrimary.withOpacity(0.30), width: 1.5),
            ),
            child: const Icon(Icons.home_work_outlined,
                size: 70, color: _C.goldPrimary),
          ),
          const SizedBox(height: 20),
          const Text(
            "لا توجد شقق",
            style: TextStyle(
                fontSize: 22, fontWeight: FontWeight.w800, color: _C.textDark),
          ),
          const SizedBox(height: 8),
          const Text(
            "أضف شقة باستخدام زر الإضافة أدناه",
            style: TextStyle(
                color: _C.textSub, fontSize: 13, fontWeight: FontWeight.w500),
          ),
        ],
      ),
    );
  }
}
