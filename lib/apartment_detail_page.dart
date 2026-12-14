import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:hijri/hijri_calendar.dart';
import 'package:printing/printing.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:flutter/services.dart'
    show rootBundle, Clipboard, ClipboardData;
import 'add_contract_page.dart';
import 'edit_contract_page.dart';

// ─── ألوان الثيم الأبيض والذهبي ──────────────
class _C {
  static const goldPrimary = Color(0xFFCB9F2B);
  static const navyIcon = Color.fromARGB(255, 8, 5, 101);
  // ignore: unused_field
  static const goldDark = Color(0xFF8A6A10);
  static const goldText = Color(0xFF7A5500);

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
}

// ─── نغمة الحالة (لون + نص + أيقونة) ──────────
class _Tone {
  const _Tone(this.color, this.label, this.icon);
  final Color color;
  final String label;
  final IconData icon;
}

// ─── عنصر معلومة في الشبكة ───────────────────
class _InfoItem {
  const _InfoItem(this.icon, this.label, this.value,
      {this.color, this.copyable = false, this.ltr = false});
  final IconData icon;
  final String label;
  final String value;
  final Color? color;
  final bool copyable;
  final bool ltr;
}

class ApartmentDetailPage extends StatefulWidget {
  final String apartmentId;
  final String apartmentNumber;

  const ApartmentDetailPage({
    super.key,
    required this.apartmentId,
    required this.apartmentNumber,
  });

  @override
  State<ApartmentDetailPage> createState() => _ApartmentDetailPageState();
}

class _ApartmentDetailPageState extends State<ApartmentDetailPage>
    with SingleTickerProviderStateMixin {
  String get _userId => FirebaseAuth.instance.currentUser?.uid ?? '';

  String displaySaudiPhone(String phone) {
    phone = phone.trim();
    if (phone.startsWith('+966')) return '0${phone.substring(4)}';
    if (phone.startsWith('966')) return '0${phone.substring(3)}';
    return phone;
  }

  late AnimationController _animController;
  late Animation<double> _fadeAnim;

  @override
  void initState() {
    super.initState();
    _animController = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 700));
    _fadeAnim =
        CurvedAnimation(parent: _animController, curve: Curves.easeInOut);
    _animController.forward();
  }

  @override
  void dispose() {
    _animController.dispose();
    super.dispose();
  }

  // ─── أرشفة العقد ──────────────────────────
  Future<void> _deleteContract(String contractId) async {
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
              child:
                  Icon(Icons.archive_outlined, color: _C.redAccent, size: 20),
            ),
            const SizedBox(width: 10),
            const Text("أرشفة العقد",
                style:
                    TextStyle(color: _C.textDark, fontWeight: FontWeight.bold)),
          ],
        ),
        content: const Text("هل تريد نقل العقد إلى الأرشيف؟",
            style: TextStyle(color: _C.textBody)),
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
              child: const Text("أرشفة",
                  style: TextStyle(
                      color: Colors.white, fontWeight: FontWeight.w700)),
            ),
          ),
        ],
      ),
    );
    if (confirm != true) return;
    try {
      final contractDoc = await FirebaseFirestore.instance
          .collection('contracts')
          .doc(contractId)
          .get();
      if (contractDoc.exists) {
        final contractData = contractDoc.data();
        // ✅ نقل العقد للأرشيف بنفس المعرف في عملية واحدة (batch)
        final db = FirebaseFirestore.instance;
        final batch = db.batch();
        batch.set(db.collection('contracts_archive').doc(contractId), {
          ...?contractData,
          'archivedAt': FieldValue.serverTimestamp(),
        });
        batch.delete(db.collection('contracts').doc(contractId));
        await batch.commit();
      }
      if (mounted) _showSnack("تم نقل العقد إلى الأرشيف", _C.orangeAccent);
    } catch (e) {
      if (mounted) _showSnack("خطأ في الأرشفة: $e", _C.redAccent);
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

  // ─── حسابات ───────────────────────────────
  double _calculateRemainingAmount(List<dynamic> installments) {
    double r = 0;
    for (var i in installments) {
      if (i['isPaid'] != true)
        r += double.tryParse(i['amount']?.toString() ?? '0') ?? 0;
    }
    return r;
  }

  double _calculatePaidAmount(List<dynamic> installments) {
    double p = 0;
    for (var i in installments) {
      if (i['isPaid'] == true)
        p += double.tryParse(i['amount']?.toString() ?? '0') ?? 0;
    }
    return p;
  }

  // ─── PDF ──────────────────────────────────
  Future<void> _exportContractToPdf(
      Map<String, dynamic> contract, Map<String, dynamic> apartment) async {
    pw.Font ttf;
    try {
      final fontData = await rootBundle.load('assets/fonts/Cairo-Regular.ttf');
      ttf = pw.Font.ttf(fontData);
    } catch (_) {
      ttf = pw.Font.helvetica();
    }

    final pdf = pw.Document();
    final installments = contract['installments'] as List? ?? [];
    final paidAmount = _calculatePaidAmount(installments);
    final remaining = _calculateRemainingAmount(installments);
    final calLabel = contract['calendarType'] == 'hijri' ? 'هجري' : 'ميلادي';

    pdf.addPage(pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(20),
      theme: pw.ThemeData.withFont(base: ttf, bold: ttf),
      build: (ctx) => [
        pw.Directionality(
          textDirection: pw.TextDirection.rtl,
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Center(
                  child: pw.Text('عقد إيجار',
                      style: pw.TextStyle(
                          fontSize: 28, fontWeight: pw.FontWeight.bold))),
              pw.SizedBox(height: 20),
              _pdfSection('بيانات العقد', [
                _pdfRow('رقم العقد', contract['contractNumber'] ?? ''),
                _pdfRow('اسم المستأجر', contract['tenantName'] ?? ''),
                _pdfRow('الجوال', contract['phone'] ?? ''),
                _pdfRow('تاريخ العقد', contract['contractDate'] ?? ''),
                _pdfRow('مدة العقد', contract['contractDuration'] ?? ''),
                _pdfRow('تاريخ الانتهاء', contract['endDate'] ?? ''),
                _pdfRow(
                    'الإيجار الأساسي', "${contract['rentAmount'] ?? '0'} ر.س"),
                _pdfRow('نوع الإيجار', contract['rentType'] ?? ''),
                _pdfRow(
                    'المبلغ المدفوع', "${paidAmount.toStringAsFixed(0)} ر.س"),
                _pdfRow(
                    'المبلغ المتبقي', "${remaining.toStringAsFixed(0)} ر.س"),
                _pdfRow('نوع التقويم', calLabel),
              ]),
              pw.SizedBox(height: 20),
              _pdfSection('بيانات المالك والعقار', [
                _pdfRow('اسم المالك', contract['ownerName'] ?? ''),
                _pdfRow('جوال المالك', contract['ownerPhone'] ?? ''),
                _pdfRow('المدينة', contract['city'] ?? ''),
                _pdfRow('الحي', contract['district'] ?? ''),
                _pdfRow('العقار', contract['propertyName'] ?? ''),
                _pdfRow('رقم الشقة',
                    (contract['apartmentNumber'] ?? '').toString()),
                _pdfRow('الدور', contract['floor'] ?? ''),
              ]),
              if (apartment.isNotEmpty) ...[
                pw.SizedBox(height: 20),
                _pdfSection('تفاصيل إضافية للشقة', [
                  _pdfRow('نوع الشقة', apartment['type'] ?? ''),
                  _pdfRow('دورات المياه', apartment['bathrooms'] ?? ''),
                  _pdfRow(
                      'مطبخ', apartment['hasKitchen'] == true ? 'نعم' : 'لا'),
                  if ((apartment['electricityMeterNumber'] ?? '')
                      .toString()
                      .trim()
                      .isNotEmpty)
                    _pdfRow('رقم عداد الكهرباء',
                        apartment['electricityMeterNumber'].toString()),
                ]),
              ],
              pw.SizedBox(height: 20),
              if (installments.isNotEmpty) ...[
                pw.Text('جدول الأقساط',
                    style: pw.TextStyle(
                        fontSize: 18, fontWeight: pw.FontWeight.bold)),
                pw.SizedBox(height: 10),
                pw.Table(
                  border: pw.TableBorder.all(color: PdfColors.grey600),
                  columnWidths: {
                    0: const pw.FlexColumnWidth(0.7),
                    1: const pw.FlexColumnWidth(2),
                    2: const pw.FlexColumnWidth(1.5),
                    3: const pw.FlexColumnWidth(1.2),
                  },
                  children: [
                    pw.TableRow(
                      decoration:
                          const pw.BoxDecoration(color: PdfColors.grey300),
                      children: [
                        _pdfHeader('القسط'),
                        _pdfHeader('تاريخ الاستحقاق'),
                        _pdfHeader('المبلغ'),
                        _pdfHeader('الحالة'),
                      ],
                    ),
                    ...List.generate(installments.length, (i) {
                      final inst = installments[i];
                      return pw.TableRow(children: [
                        _pdfCell('${i + 1}'),
                        _pdfCell(inst['dueDate'] ?? ''),
                        _pdfCell("${inst['amount'] ?? '0'} ر.س"),
                        _pdfCell(
                            inst['isPaid'] == true ? 'مدفوع' : 'غير مدفوع'),
                      ]);
                    }),
                  ],
                ),
              ],
              pw.SizedBox(height: 20),
              if ((contract['notes'] ?? '').toString().isNotEmpty)
                _pdfSection('ملاحظات', [
                  pw.Text(contract['notes'] ?? '',
                      style: const pw.TextStyle(fontSize: 12)),
                ]),
              pw.SizedBox(height: 40),
              pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  pw.Column(children: [
                    pw.Text('توقيع المالك'),
                    pw.SizedBox(height: 30),
                    pw.Text('_______________'),
                  ]),
                  pw.Column(children: [
                    pw.Text('توقيع المستأجر'),
                    pw.SizedBox(height: 30),
                    pw.Text('_______________'),
                  ]),
                ],
              ),
            ],
          ),
        ),
      ],
    ));

    final bytes = await pdf.save();
    await Printing.sharePdf(
        bytes: bytes, filename: 'contract_${contract['contractNumber']}.pdf');
  }

  pw.Widget _pdfSection(String title, List<pw.Widget> children) => pw.Container(
        padding: const pw.EdgeInsets.all(10),
        decoration: pw.BoxDecoration(
            border: pw.Border.all(color: PdfColors.grey400),
            borderRadius: pw.BorderRadius.circular(8)),
        child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Text(title,
                  style: pw.TextStyle(
                      fontSize: 18, fontWeight: pw.FontWeight.bold)),
              pw.SizedBox(height: 8),
              ...children,
            ]),
      );

  pw.Widget _pdfRow(String label, String value) => pw.Padding(
        padding: const pw.EdgeInsets.symmetric(vertical: 4),
        child: pw.Row(children: [
          pw.SizedBox(
              width: 120,
              child: pw.Text(label,
                  style: pw.TextStyle(fontWeight: pw.FontWeight.bold))),
          pw.Text(':  $value'),
        ]),
      );

  pw.Widget _pdfHeader(String t) => pw.Padding(
        padding: const pw.EdgeInsets.all(8),
        child: pw.Text(t,
            style: pw.TextStyle(fontWeight: pw.FontWeight.bold),
            textAlign: pw.TextAlign.center),
      );

  pw.Widget _pdfCell(String t) => pw.Padding(
        padding: const pw.EdgeInsets.all(6),
        child: pw.Text(t, textAlign: pw.TextAlign.center),
      );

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
              _buildAppBar(),
              Expanded(
                child: StreamBuilder<DocumentSnapshot>(
                  stream: FirebaseFirestore.instance
                      .collection('apartments')
                      .doc(widget.apartmentId)
                      .snapshots(),
                  builder: (context, aptSnap) {
                    if (aptSnap.hasError) {
                      return Center(
                          child: Text("خطأ: ${aptSnap.error}",
                              style: const TextStyle(color: _C.textBody)));
                    }
                    if (!aptSnap.hasData) {
                      return const Center(
                          child: CircularProgressIndicator(
                              color: _C.goldPrimary, strokeWidth: 2.5));
                    }
                    final aptData =
                        aptSnap.data!.data() as Map<String, dynamic>?;
                    if (aptData == null) {
                      return const Center(
                          child: Text("لا توجد بيانات",
                              style: TextStyle(color: _C.textBody)));
                    }

                    return LayoutBuilder(
                      builder: (context, screenConstraints) {
                        final horizontalPadding =
                            screenConstraints.maxWidth >= 700
                                ? 24.0
                                : screenConstraints.maxWidth * 0.04;

                        return SingleChildScrollView(
                          padding: EdgeInsets.symmetric(
                            horizontal: horizontalPadding,
                            vertical: 18,
                          ),
                          child: Center(
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 1300),
                              child: LayoutBuilder(
                                builder: (context, innerConstraints) {
                                  final isWide =
                                      innerConstraints.maxWidth >= 820;

                                  final apartmentCard =
                                      _buildApartmentCard(aptData);

                                  final contractSection =
                                      StreamBuilder<QuerySnapshot>(
                                    stream: FirebaseFirestore.instance
                                        .collection('contracts')
                                        .where('apartmentId',
                                            isEqualTo: widget.apartmentId)
                                        .where('userId', isEqualTo: _userId)
                                        .orderBy('createdAt', descending: true)
                                        .snapshots(),
                                    builder: (context, cSnap) {
                                      if (cSnap.hasError) {
                                        return Center(
                                            child: Text("خطأ: ${cSnap.error}",
                                                style: const TextStyle(
                                                    color: _C.textBody)));
                                      }
                                      if (cSnap.connectionState ==
                                          ConnectionState.waiting) {
                                        return const Center(
                                            child: CircularProgressIndicator(
                                                color: _C.goldPrimary,
                                                strokeWidth: 2.5));
                                      }
                                      final contracts = cSnap.data!.docs;
                                      if (contracts.isNotEmpty) {
                                        final contract = contracts.first.data()
                                            as Map<String, dynamic>;
                                        return _buildContractCard(
                                          contracts.first.id,
                                          contract,
                                          aptData,
                                          contract['installments'] ?? [],
                                        );
                                      }
                                      return _buildEmptyContractCard();
                                    },
                                  );

                                  if (isWide) {
                                    return Row(
                                      textDirection: TextDirection.rtl,
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        SizedBox(
                                            width: 380, child: apartmentCard),
                                        const SizedBox(width: 16),
                                        Expanded(child: contractSection),
                                      ],
                                    );
                                  }

                                  return Column(
                                    children: [
                                      apartmentCard,
                                      const SizedBox(height: 16),
                                      contractSection,
                                      const SizedBox(height: 28),
                                    ],
                                  );
                                },
                              ),
                            ),
                          ),
                        );
                      },
                    );
                  },
                ),
              ),
            ],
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
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: _C.whiteCard,
        border:
            const Border(bottom: BorderSide(color: _C.borderGray, width: 1)),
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
          GestureDetector(
            onTap: () => Navigator.pop(context),
            child: Container(
              padding: const EdgeInsets.all(9),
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
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  "شقة ${widget.apartmentNumber}",
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                      color: _C.textDark,
                      fontSize: 20,
                      fontWeight: FontWeight.w800),
                ),
                const Text(
                  "التفاصيل والعقود",
                  style: TextStyle(
                      color: _C.textSub,
                      fontSize: 12,
                      fontWeight: FontWeight.w500),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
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
            child: const Icon(Icons.add_business_rounded,
                color: _C.goldText, size: 22),
          ),
        ],
      ),
    );
  }

  // ══════════════════════════════════════════
  //  أدوات عامة
  // ══════════════════════════════════════════
  String _s(dynamic v) => (v ?? '').toString().trim();
  String _orDash(String v) => v.isEmpty ? '-' : v;

  String _money(double v) {
    final str = v.toStringAsFixed(v % 1 == 0 ? 0 : 2);
    final parts = str.split('.');
    final intPart =
        parts[0].replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (m) => ',');
    return parts.length > 1 ? '$intPart.${parts[1]}' : intPart;
  }

  double _num(dynamic v) => double.tryParse(_s(v).replaceAll(',', '')) ?? 0;

  /// يقبل الهجري (يوم/شهر/سنة) والميلادي (ISO)
  DateTime? _parseDate(String s) {
    try {
      if (s.contains('/')) {
        final p = s.split('/');
        if (p.length != 3) return null;
        final h = HijriCalendar();
        final g = h.hijriToGregorian(
            int.parse(p[2]), int.parse(p[1]), int.parse(p[0]));
        return DateTime(g.year, g.month, g.day);
      }
      final d = DateTime.parse(s);
      return DateTime(d.year, d.month, d.day);
    } catch (_) {
      return null;
    }
  }

  DateTime get _today {
    final n = DateTime.now();
    return DateTime(n.year, n.month, n.day);
  }

  String _rentTypeLabel(String raw) {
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
    return map[raw.toLowerCase()] ?? raw;
  }

  _Tone _contractTone(Map<String, dynamic> c) {
    final end = _parseDate(_s(c['endDate']));
    if (end == null) {
      return const _Tone(_C.greenAccent, 'نشط', Icons.check_circle_rounded);
    }
    final diff = end.difference(_today).inDays;
    if (diff < 0) {
      return const _Tone(_C.redAccent, 'منتهي', Icons.cancel_rounded);
    }
    if (diff <= 30) {
      return _Tone(
          _C.orangeAccent, 'ينتهي خلال $diff يوم', Icons.warning_amber_rounded);
    }
    return const _Tone(_C.greenAccent, 'نشط', Icons.check_circle_rounded);
  }

  // ══════════════════════════════════════════
  //  غلاف الكارت الموحّد
  // ══════════════════════════════════════════
  Widget _card({required Widget child, Color? accent}) {
    return Container(
      decoration: BoxDecoration(
        color: _C.whiteCard,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
            color: accent == null ? _C.borderGray : accent.withOpacity(0.28)),
        boxShadow: [
          BoxShadow(
              color: (accent ?? Colors.black)
                  .withOpacity(accent == null ? 0.06 : 0.09),
              blurRadius: 18,
              offset: const Offset(0, 6)),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: Directionality(
          textDirection: TextDirection.rtl,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(height: 4, color: accent ?? _C.goldPrimary),
              Padding(padding: const EdgeInsets.all(16), child: child),
            ],
          ),
        ),
      ),
    );
  }

  // ══════════════════════════════════════════
  //  بطاقة معلومات الشقة
  // ══════════════════════════════════════════
  Widget _buildApartmentCard(Map<String, dynamic> aptData) {
    final aptNum = _s(aptData['apartmentNumber']).isEmpty
        ? widget.apartmentNumber
        : _s(aptData['apartmentNumber']);
    final type = _s(aptData['type']);
    final meter = _s(aptData['electricityMeterNumber']);
    final hasKitchen = aptData['hasKitchen'] == true;

    return _card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              _aptBadge(aptNum),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('معلومات الشقة',
                        style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                            color: _C.textDark)),
                    const SizedBox(height: 2),
                    Text(type.isEmpty ? 'شقة سكنية' : type,
                        style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: _C.textSub)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          _infoGrid([
            _InfoItem(
                Icons.layers_rounded, 'الدور', _orDash(_s(aptData['floor']))),
            _InfoItem(Icons.meeting_room_rounded, 'النوع', _orDash(type)),
            _InfoItem(Icons.bathroom_rounded, 'دورات المياه',
                _orDash(_s(aptData['bathrooms']))),
            _InfoItem(Icons.kitchen_rounded, 'المطبخ',
                hasKitchen ? 'يوجد' : 'لا يوجد',
                color: hasKitchen ? _C.greenAccent : _C.redAccent),
          ], minTileWidth: 130),
          if (meter.isNotEmpty) ...[
            const SizedBox(height: 10),
            _meterStrip(meter),
          ],
        ],
      ),
    );
  }

  Widget _aptBadge(String aptNum) {
    return Container(
      width: 58,
      height: 58,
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
              child: Text(aptNum,
                  style: const TextStyle(
                      color: _C.navyIcon,
                      fontSize: 22,
                      fontWeight: FontWeight.w900,
                      height: 1.15)),
            ),
          ),
        ],
      ),
    );
  }

  // ══════════════════════════════════════════
  //  بطاقة العقد
  //  رأس المستأجر ← الملخص المالي ← المدة ← المالك والعقار ← ملاحظات ← الأقساط ← أزرار
  // ══════════════════════════════════════════
  Widget _buildContractCard(
    String contractId,
    Map<String, dynamic> contract,
    Map<String, dynamic> aptData,
    List<dynamic> installments,
  ) {
    final paid = _calculatePaidAmount(installments);
    final remaining = _calculateRemainingAmount(installments);
    final rent = _num(contract['rentAmount']);
    final calLabel = contract['calendarType'] == 'hijri' ? 'هجري' : 'ميلادي';
    final tone = _contractTone(contract);
    final tenant = _s(contract['tenantName']);
    final phone = displaySaudiPhone(_s(contract['phone']));
    final ownerPhone = displaySaudiPhone(_s(contract['ownerPhone']));
    final contractNo = _s(contract['contractNumber']);
    final notes = _noteItemsOf(contract);
    final paidCount =
        installments.where((i) => i is Map && i['isPaid'] == true).length;

    return _card(
      accent: tone.color,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // ── رأس المستأجر ──
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  color: _C.goldPrimary.withOpacity(0.12),
                  shape: BoxShape.circle,
                  border: Border.all(color: _C.goldPrimary.withOpacity(0.35)),
                ),
                alignment: Alignment.center,
                child: tenant.isEmpty
                    ? const Icon(Icons.person_rounded,
                        color: _C.goldDark, size: 26)
                    : Text(tenant.characters.first,
                        style: const TextStyle(
                            color: _C.goldDark,
                            fontSize: 22,
                            fontWeight: FontWeight.w900)),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('المستأجر',
                        style: TextStyle(
                            color: _C.textSub,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600)),
                    Text(_orDash(tenant),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            color: _C.textDark,
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                            height: 1.3)),
                    if (phone.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      InkWell(
                        borderRadius: BorderRadius.circular(8),
                        onTap: () => _copyText(phone, 'جوال المستأجر'),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.phone_rounded,
                                size: 14, color: _C.textSub),
                            const SizedBox(width: 4),
                            Text(phone,
                                textDirection: TextDirection.ltr,
                                style: const TextStyle(
                                    color: _C.textBody,
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700)),
                            const SizedBox(width: 6),
                            const Icon(Icons.copy_rounded,
                                size: 13, color: _C.goldPrimary),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 8),
              _statusPill(tone),
            ],
          ),
          if (contractNo.isNotEmpty) ...[
            const SizedBox(height: 12),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: _contractBadge(contractNo),
            ),
          ],

          // ── الملخص المالي ──
          const SizedBox(height: 16),
          _financePanel(rent, paid, remaining),

          // ── مدة العقد ──
          const SizedBox(height: 18),
          _sectionTitle('مدة العقد'),
          const SizedBox(height: 10),
          _infoGrid([
            _InfoItem(Icons.calendar_today_rounded, 'تاريخ العقد',
                _orDash(_s(contract['contractDate']))),
            _InfoItem(Icons.event_rounded, 'تاريخ الانتهاء',
                _orDash(_s(contract['endDate'])),
                color: tone.color == _C.greenAccent ? null : tone.color),
            _InfoItem(Icons.timer_rounded, 'مدة العقد',
                _orDash(_s(contract['contractDuration']))),
            _InfoItem(Icons.event_repeat_rounded, 'نوع الإيجار',
                _orDash(_rentTypeLabel(_s(contract['rentType'])))),
            _InfoItem(Icons.date_range_rounded, 'التقويم', calLabel),
          ]),

          // ── المالك والعقار ──
          const SizedBox(height: 18),
          _sectionTitle('المالك والعقار'),
          const SizedBox(height: 10),
          _infoGrid([
            _InfoItem(Icons.person_outline_rounded, 'اسم المالك',
                _orDash(_s(contract['ownerName']))),
            _InfoItem(
                Icons.phone_android_rounded, 'جوال المالك', _orDash(ownerPhone),
                copyable: ownerPhone.isNotEmpty, ltr: true),
            _InfoItem(Icons.home_work_rounded, 'العقار',
                _orDash(_s(contract['propertyName']))),
            _InfoItem(Icons.location_city_rounded, 'المدينة',
                _orDash(_s(contract['city']))),
            _InfoItem(
                Icons.map_rounded, 'الحي', _orDash(_s(contract['district']))),
          ]),

          // ── ملاحظات ──
          if (notes.isNotEmpty) ...[
            const SizedBox(height: 16),
            _buildNotesBox(notes),
          ],

          // ── جدول الأقساط ──
          if (installments.isNotEmpty) ...[
            const SizedBox(height: 18),
            _sectionTitle('جدول الأقساط',
                trailing: '$paidCount / ${installments.length} مدفوع'),
            const SizedBox(height: 10),
            _installmentsList(installments),
          ],

          // ── الأزرار ──
          Container(
            height: 1,
            margin: const EdgeInsets.symmetric(vertical: 16),
            color: _C.borderGray,
          ),
          Row(
            children: [
              Expanded(
                flex: 2,
                child: _btn(
                  label: 'تعديل العقد',
                  icon: Icons.edit_rounded,
                  color: _C.blueAccent,
                  filled: true,
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                        builder: (_) => EditContractPage(
                            contractId: contractId, data: contract)),
                  ).then((_) => setState(() {})),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _btn(
                  label: 'PDF',
                  icon: Icons.picture_as_pdf_rounded,
                  color: _C.redAccent,
                  onTap: () => _exportContractToPdf(contract, aptData),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _btn(
                  label: 'أرشفة',
                  icon: Icons.archive_outlined,
                  color: const Color(0xFF6B7280),
                  onTap: () => _deleteContract(contractId),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // ── الملخص المالي + شريط التقدم ───────────────
  Widget _financePanel(double rent, double paid, double remaining) {
    final total = paid + remaining;
    final progress = total > 0 ? (paid / total).clamp(0.0, 1.0) : 0.0;

    Widget stat(String label, double v, Color c) => Expanded(
          child: Column(
            children: [
              Text(label,
                  style: const TextStyle(
                      fontSize: 11,
                      color: _C.textSub,
                      fontWeight: FontWeight.w600)),
              const SizedBox(height: 4),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text('${_money(v)} ر.س',
                    style: TextStyle(
                        fontSize: 16, color: c, fontWeight: FontWeight.w900)),
              ),
            ],
          ),
        );

    Widget vDivider() => Container(width: 1, height: 34, color: _C.borderGray);

    return Container(
      padding: const EdgeInsets.fromLTRB(12, 14, 12, 12),
      decoration: BoxDecoration(
        color: _C.whiteBg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _C.borderGray.withOpacity(0.8)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              stat('الإيجار', rent, _C.textDark),
              vDivider(),
              stat('المدفوع', paid, _C.greenAccent),
              vDivider(),
              stat('المتبقي', remaining, _C.redAccent),
            ],
          ),
          if (total > 0) ...[
            const SizedBox(height: 12),
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: LinearProgressIndicator(
                value: progress.toDouble(),
                minHeight: 8,
                backgroundColor: _C.redAccent.withOpacity(0.12),
                valueColor: const AlwaysStoppedAnimation<Color>(_C.greenAccent),
              ),
            ),
            const SizedBox(height: 6),
            Text('تم سداد ${(progress * 100).round()}٪',
                style: const TextStyle(
                    fontSize: 11.5,
                    color: _C.textSub,
                    fontWeight: FontWeight.w700)),
          ],
        ],
      ),
    );
  }

  // ── قائمة الأقساط ─────────────────────────────
  Widget _installmentsList(List<dynamic> installments) {
    final today = _today;

    // أقرب قسط غير مدفوع = "القادم"
    int? nextIdx;
    DateTime? nextDate;
    for (var i = 0; i < installments.length; i++) {
      final inst = installments[i];
      if (inst is! Map || inst['isPaid'] == true) continue;
      final d = _parseDate(_s(inst['dueDate']));
      if (nextIdx == null ||
          (d != null && (nextDate == null || d.isBefore(nextDate)))) {
        nextIdx = i;
        nextDate = d;
      }
    }

    final rows = <Widget>[];
    for (var i = 0; i < installments.length; i++) {
      final inst = installments[i];
      if (inst is! Map) continue;
      final isPaid = inst['isPaid'] == true;
      final due = _parseDate(_s(inst['dueDate']));
      final diff = due?.difference(today).inDays;
      final overdue = !isPaid && diff != null && diff < 0;
      final isNext = !isPaid && i == nextIdx;

      final Color c = isPaid
          ? _C.greenAccent
          : overdue
              ? _C.redAccent
              : isNext
                  ? _C.goldDark
                  : _C.textSub;
      final String status = isPaid
          ? 'مدفوع'
          : overdue
              ? 'متأخر'
              : isNext
                  ? 'القادم'
                  : 'لم يُدفع';
      final String? hint = isPaid || diff == null
          ? null
          : overdue
              ? 'متأخر ${-diff} يوم'
              : diff == 0
                  ? 'مستحق اليوم'
                  : isNext
                      ? 'بعد $diff يوم'
                      : null;

      if (rows.isNotEmpty) {
        rows.add(const Divider(color: _C.borderGray, height: 1));
      }
      rows.add(Container(
        color: isNext || overdue ? c.withOpacity(0.06) : Colors.transparent,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
        child: Row(
          children: [
            Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: isPaid || overdue || isNext ? c : Colors.transparent,
                border: Border.all(color: c.withOpacity(0.5)),
              ),
              alignment: Alignment.center,
              child: isPaid
                  ? const Icon(Icons.check_rounded,
                      color: Colors.white, size: 17)
                  : Text('${i + 1}',
                      style: TextStyle(
                          color: overdue || isNext ? Colors.white : c,
                          fontWeight: FontWeight.w800,
                          fontSize: 13)),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(_orDash(_s(inst['dueDate'])),
                      style: TextStyle(
                          color: isPaid ? _C.textSub : _C.textDark,
                          fontWeight: FontWeight.w700,
                          fontSize: 13.5)),
                  if (hint != null)
                    Text(hint,
                        style: TextStyle(
                            color: c,
                            fontSize: 11,
                            fontWeight: FontWeight.w700)),
                ],
              ),
            ),
            Text('${_money(_num(inst['amount']))} ر.س',
                style: TextStyle(
                    color: isPaid ? _C.textSub : _C.textDark,
                    fontWeight: FontWeight.w800,
                    fontSize: 13.5)),
            const SizedBox(width: 10),
            Container(
              width: 62,
              padding: const EdgeInsets.symmetric(vertical: 4),
              decoration: BoxDecoration(
                color: c.withOpacity(0.10),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: c.withOpacity(0.25)),
              ),
              alignment: Alignment.center,
              child: Text(status,
                  style: TextStyle(
                      color: c, fontSize: 11, fontWeight: FontWeight.w800)),
            ),
          ],
        ),
      ));
    }

    return Container(
      decoration: BoxDecoration(
        color: _C.whiteCard,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _C.borderGray),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(children: rows),
    );
  }

  // ══════════════════════════════════════════
  //  بطاقة فارغة – لا يوجد مستأجر
  // ══════════════════════════════════════════
  Widget _buildEmptyContractCard() {
    return _card(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 8),
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.all(22),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: _C.goldPrimary.withOpacity(0.10),
                border: Border.all(
                    color: _C.goldPrimary.withOpacity(0.30), width: 1.5),
              ),
              child: const Icon(Icons.person_off_rounded,
                  size: 52, color: _C.goldPrimary),
            ),
            const SizedBox(height: 18),
            const Text('لا يوجد مستأجر حالياً',
                style: TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.w800,
                    color: _C.textDark)),
            const SizedBox(height: 6),
            const Text('أضف عقداً لتسكين مستأجر في هذه الشقة',
                textAlign: TextAlign.center,
                style: TextStyle(color: _C.textSub, fontSize: 13)),
            const SizedBox(height: 22),
            SizedBox(
              width: 220,
              child: _btn(
                label: 'تسكين مستأجر',
                icon: Icons.add_home_rounded,
                color: _C.goldPrimary,
                filled: true,
                onColor: _C.goldText,
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                      builder: (_) =>
                          AddContractPage(apartmentId: widget.apartmentId)),
                ).then((_) => setState(() {})),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ══════════════════════════════════════════
  //  مكوّنات مساعدة
  // ══════════════════════════════════════════
  void _copyText(String text, String label) {
    if (text.trim().isEmpty) return;
    Clipboard.setData(ClipboardData(text: text.trim()));
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Text('تم نسخ $label', textDirection: TextDirection.rtl),
        duration: const Duration(seconds: 2),
        behavior: SnackBarBehavior.floating,
      ));
  }

  Widget _copyButton(String text, String label) => InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: () => _copyText(text, label),
        child: Container(
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            color: _C.goldPrimary.withOpacity(0.10),
            borderRadius: BorderRadius.circular(8),
          ),
          child:
              const Icon(Icons.copy_rounded, size: 16, color: _C.goldPrimary),
        ),
      );

  List<String> _noteItemsOf(Map<String, dynamic> c) {
    final items = c['noteItems'];
    if (items is List && items.isNotEmpty) {
      return items
          .map((e) => e.toString().trim())
          .where((e) => e.isNotEmpty)
          .toList();
    }
    final text = (c['notes'] ?? '').toString().trim();
    if (text.isEmpty) return [];
    return text
        .split('\n')
        .map((l) => l.replaceFirst(RegExp(r'^\s*\d+\s*[-.)]\s*'), '').trim())
        .where((l) => l.isNotEmpty)
        .toList();
  }

  /// القيمة القابلة للنسخ من البند: ما بعد النقطتين إن وجدت
  String _noteCopyValue(String item) {
    final i = item.indexOf(':');
    if (i != -1 && i < item.length - 1) {
      final v = item.substring(i + 1).trim();
      if (v.isNotEmpty) return v;
    }
    return item;
  }

  Widget _buildNotesBox(List<String> notes) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      decoration: BoxDecoration(
        color: _C.surfaceGray,
        borderRadius: BorderRadius.circular(11),
        border: Border.all(color: _C.borderGray),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            textDirection: TextDirection.rtl,
            children: [
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: _C.goldPrimary.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Icon(Icons.note_rounded,
                    size: 16, color: _C.goldPrimary),
              ),
              const SizedBox(width: 10),
              const Text('ملاحظات',
                  style: TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 12,
                      color: _C.textSub)),
            ],
          ),
          const SizedBox(height: 6),
          ...List.generate(notes.length, (i) {
            final item = notes[i];
            final hasValue = item.contains(':');
            return Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Row(
                textDirection: TextDirection.rtl,
                children: [
                  Text('${i + 1}- ',
                      style: const TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.bold,
                          color: _C.goldPrimary)),
                  Expanded(
                    child: SelectableText(item,
                        textDirection: TextDirection.rtl,
                        style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: _C.textDark)),
                  ),
                  const SizedBox(width: 6),
                  _copyButton(_noteCopyValue(item),
                      hasValue ? item.split(':').first.trim() : 'البند'),
                ],
              ),
            );
          }),
        ],
      ),
    );
  }

  // ── عنوان قسم ─────────────────────────────────
  Widget _sectionTitle(String title, {String? trailing}) {
    return Row(
      children: [
        Container(
          width: 4,
          height: 16,
          decoration: BoxDecoration(
            color: _C.goldPrimary,
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        const SizedBox(width: 8),
        Text(title,
            style: const TextStyle(
                fontSize: 14.5,
                fontWeight: FontWeight.w800,
                color: _C.textDark)),
        const Spacer(),
        if (trailing != null)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: _C.surfaceGray,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: _C.borderGray),
            ),
            child: Text(trailing,
                style: const TextStyle(
                    color: _C.textBody,
                    fontSize: 11,
                    fontWeight: FontWeight.w700)),
          ),
      ],
    );
  }

  // ── شبكة معلومات متجاوبة (1–3 أعمدة) ─────────
  Widget _infoGrid(List<_InfoItem> items, {double minTileWidth = 150}) {
    return LayoutBuilder(builder: (context, c) {
      const gap = 8.0;
      var cols = ((c.maxWidth + gap) / (minTileWidth + gap)).floor();
      if (cols < 1) cols = 1;
      if (cols > 3) cols = 3;
      final w = (c.maxWidth - gap * (cols - 1)) / cols;
      return Wrap(
        spacing: gap,
        runSpacing: gap,
        children: [
          for (final it in items) SizedBox(width: w, child: _infoTile(it)),
        ],
      );
    });
  }

  Widget _infoTile(_InfoItem it) {
    final tile = Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
      decoration: BoxDecoration(
        color: _C.whiteBg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _C.borderGray.withOpacity(0.8)),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: (it.color ?? _C.goldPrimary).withOpacity(0.12),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(it.icon, size: 15, color: it.color ?? _C.goldDark),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(it.label,
                    style: const TextStyle(
                        fontSize: 10.5,
                        color: _C.textSub,
                        fontWeight: FontWeight.w600)),
                const SizedBox(height: 1),
                Text(it.value,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    textDirection:
                        it.ltr ? TextDirection.ltr : TextDirection.rtl,
                    style: TextStyle(
                        fontSize: 13.5,
                        color: it.color ?? _C.textDark,
                        fontWeight: FontWeight.w800)),
              ],
            ),
          ),
          if (it.copyable) ...[
            const SizedBox(width: 4),
            Icon(Icons.copy_rounded,
                size: 14, color: _C.goldPrimary.withOpacity(0.9)),
          ],
        ],
      ),
    );
    if (!it.copyable) return tile;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => _copyText(it.value, it.label),
        child: tile,
      ),
    );
  }

  // ── شارة الحالة ───────────────────────────────
  Widget _statusPill(_Tone tone) {
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 120),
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
              child: Text(tone.label,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                      color: tone.color,
                      fontWeight: FontWeight.w800,
                      fontSize: 11.5,
                      height: 1.2)),
            ),
          ],
        ),
      ),
    );
  }

  // ── شارة رقم العقد (اضغط للنسخ) ───────────────
  Widget _contractBadge(String no) {
    return Material(
      color: _C.textDark,
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: () => _copyText(no, 'رقم العقد'),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.description_rounded,
                  size: 14, color: _C.goldPrimary),
              const SizedBox(width: 5),
              Flexible(
                child: Text('عقد رقم $no',
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        color: Colors.white,
                        fontSize: 12,
                        fontWeight: FontWeight.w800)),
              ),
              const SizedBox(width: 6),
              const Icon(Icons.copy_rounded, size: 12, color: Colors.white70),
            ],
          ),
        ),
      ),
    );
  }

  // ── شريط عداد الكهرباء (اضغط للنسخ) ───────────
  Widget _meterStrip(String no) {
    return Material(
      color: _C.navyIcon.withOpacity(0.04),
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => _copyText(no, 'رقم العداد'),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: _C.navyIcon.withOpacity(0.15)),
          ),
          child: Row(
            children: [
              const Icon(Icons.electric_meter_rounded,
                  size: 16, color: _C.goldPrimary),
              const SizedBox(width: 6),
              const Text('عداد الكهرباء',
                  style: TextStyle(
                      fontSize: 11.5,
                      color: _C.textSub,
                      fontWeight: FontWeight.w700)),
              const SizedBox(width: 10),
              Expanded(
                child: Align(
                  alignment: AlignmentDirectional.centerEnd,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(no,
                        textDirection: TextDirection.ltr,
                        style: const TextStyle(
                          color: _C.navyIcon,
                          fontSize: 17,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 1.2,
                          fontFeatures: [FontFeature.tabularFigures()],
                        )),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Icon(Icons.copy_rounded,
                  size: 14, color: _C.navyIcon.withOpacity(0.5)),
            ],
          ),
        ),
      ),
    );
  }

  // ── زر ────────────────────────────────────────
  Widget _btn({
    required String label,
    required IconData icon,
    required Color color,
    required VoidCallback onTap,
    bool filled = false,
    Color onColor = Colors.white,
  }) {
    final fg = filled ? onColor : color;
    return Material(
      color: filled ? color : color.withOpacity(0.08),
      borderRadius: BorderRadius.circular(12),
      elevation: filled ? 2 : 0,
      shadowColor: color.withOpacity(0.4),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Container(
          height: 46,
          padding: const EdgeInsets.symmetric(horizontal: 8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: filled ? null : Border.all(color: color.withOpacity(0.25)),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 18, color: fg),
              const SizedBox(width: 6),
              Flexible(
                child: Text(label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        color: fg,
                        fontSize: 13.5,
                        fontWeight: FontWeight.w800)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
