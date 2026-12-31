// ignore_for_file: unused_field, duplicate_ignore

import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:intl/intl.dart' hide TextDirection;
import 'package:hijri/hijri_calendar.dart';
import 'widgets/form_grid.dart';

// ─── ألوان الثيم الأبيض والذهبي ──────────────
class _C {
  static const goldPrimary = Color(0xFFCB9F2B);
  static const goldText = Color(0xFF7A5500);
  static const whiteBg = Color(0xFFF5F5F5);
  static const whiteCard = Color(0xFFFFFFFF);
  static const surfaceGray = Color(0xFFF0F0F0);
  static const borderGray = Color(0xFFE0E0E0);
  static const textDark = Color(0xFF111111);
  static const textBody = Color(0xFF444444);
  static const textSub = Color(0xFF777777);
  // ignore: unused_field
  static const greenAccent = Color(0xFF16A34A);
  static const redAccent = Color(0xFFDC2626);
  static const orangeAccent = Color(0xFFEA580C);
}

class AddContractPage extends StatefulWidget {
  final String apartmentId;
  const AddContractPage({super.key, required this.apartmentId});

  @override
  State<AddContractPage> createState() => _AddContractPageState();
}

class _AddContractPageState extends State<AddContractPage> {
  final _formKey = GlobalKey<FormState>();
  final _contractNumberController = TextEditingController();
  final _tenantNameController = TextEditingController();
  final _rentAmountController = TextEditingController();
  final _contractDateController = TextEditingController();
  final _phoneController = TextEditingController();
  final List<String> _noteItems = [];
  final _endDateController = TextEditingController();

  String? _rentType;
  String? _contractDuration;
  int? _customDurationValue;
  String? _customDurationUnit;
  bool _isLoading = false;
  bool _useHijri = false;

  List<Map<String, dynamic>> _installments = [];
  final List<TextEditingController> _dateControllers = [];
  final List<TextEditingController> _amountControllers = [];

  String get _userId => FirebaseAuth.instance.currentUser?.uid ?? '';

  static const _hijriMonths = [
    'محرم',
    'صفر',
    'ربيع الأول',
    'ربيع الآخر',
    'جمادى الأولى',
    'جمادى الآخرة',
    'رجب',
    'شعبان',
    'رمضان',
    'شوال',
    'ذو القعدة',
    'ذو الحجة',
  ];

  @override
  void initState() {
    super.initState();
    _rentType = "سنوي";
    _updateInstallmentsByRentType();
    _setDefaultContractDate();
    _rentAmountController.addListener(_onRentAmountChanged);
  }

  String formatSaudiPhone(String phone) {
    phone = phone.trim().replaceAll(' ', '');
    if (phone.startsWith('05')) return '+966${phone.substring(1)}';
    if (phone.startsWith('966')) return '+$phone';
    if (phone.startsWith('5')) return '+966$phone';
    return phone;
  }

  @override
  void dispose() {
    _contractNumberController.dispose();
    _tenantNameController.dispose();
    _rentAmountController.removeListener(_onRentAmountChanged);
    _rentAmountController.dispose();
    _contractDateController.dispose();
    _phoneController.dispose();
    _endDateController.dispose();
    for (final c in _dateControllers) c.dispose();
    for (final c in _amountControllers) c.dispose();
    super.dispose();
  }

  String _hijriToString(HijriCalendar h) {
    final d = h.hDay.toString().padLeft(2, '0');
    final m = h.hMonth.toString().padLeft(2, '0');
    return '$d/$m/${h.hYear}';
  }

  HijriCalendar? _parseHijri(String text) {
    final parts = text.split('/');
    if (parts.length != 3) return null;
    try {
      return HijriCalendar()
        ..hDay = int.parse(parts[0])
        ..hMonth = int.parse(parts[1])
        ..hYear = int.parse(parts[2]);
    } catch (_) {
      return null;
    }
  }

  int _hijriDaysInMonth(int year, int month) {
    const longMonths = {1, 3, 5, 7, 9, 11};
    if (longMonths.contains(month)) return 30;
    if (month == 12) {
      final cycle = year % 30;
      const leapYears = {2, 5, 7, 10, 13, 16, 18, 21, 24, 26, 29};
      return leapYears.contains(cycle) ? 30 : 29;
    }
    return 29;
  }

  void _setDefaultContractDate() {
    if (_useHijri) {
      _contractDateController.text = _hijriToString(HijriCalendar.now());
    } else {
      _contractDateController.text =
          DateFormat('yyyy-MM-dd').format(DateTime.now());
    }
    _updateEndDate();
  }

  void _updateEndDate() {
    if (_contractDateController.text.isEmpty || _contractDuration == null) {
      _endDateController.clear();
      return;
    }

    if (_contractDuration == "بالأيام" || _contractDuration == "بالأشهر") {
      if (_customDurationValue == null || _customDurationValue! <= 0) {
        _endDateController.clear();
        return;
      }

      if (_useHijri) {
        final h = _parseHijri(_contractDateController.text);
        if (h == null) {
          _endDateController.clear();
          return;
        }

        if (_contractDuration == "بالأيام") {
          int day = h.hDay;
          int month = h.hMonth;
          int year = h.hYear;
          int remainingDays = _customDurationValue!;

          while (remainingDays > 0) {
            final daysInMonth = _hijriDaysInMonth(year, month);
            final leftInMonth = daysInMonth - day;
            if (remainingDays <= leftInMonth) {
              day += remainingDays;
              remainingDays = 0;
            } else {
              remainingDays -= (leftInMonth + 1);
              day = 1;
              month++;
              if (month > 12) {
                month = 1;
                year++;
              }
            }
          }

          final end = HijriCalendar()
            ..hDay = day
            ..hMonth = month
            ..hYear = year;
          _endDateController.text = _hijriToString(end);
          return;
        }

        int totalMonths = (h.hMonth - 1) + _customDurationValue!;
        int year = h.hYear + (totalMonths ~/ 12);
        int month = (totalMonths % 12) + 1;
        int day = h.hDay;
        final maxDay = _hijriDaysInMonth(year, month);
        if (day > maxDay) day = maxDay;

        final end = HijriCalendar()
          ..hDay = day
          ..hMonth = month
          ..hYear = year;
        _endDateController.text = _hijriToString(end);
        return;
      } else {
        final parts = _contractDateController.text.split('-');
        if (parts.length != 3) {
          _endDateController.clear();
          return;
        }

        try {
          final base = DateTime(
            int.parse(parts[0]),
            int.parse(parts[1]),
            int.parse(parts[2]),
          );

          DateTime newDate;
          if (_contractDuration == "بالأيام") {
            newDate = base.add(Duration(days: _customDurationValue!));
          } else {
            newDate = DateTime(
              base.year,
              base.month + _customDurationValue!,
              base.day,
            );
          }

          _endDateController.text = DateFormat('yyyy-MM-dd').format(newDate);
          return;
        } catch (_) {
          _endDateController.clear();
          return;
        }
      }
    }

    int yearsToAdd;
    switch (_contractDuration) {
      case "سنتين":
        yearsToAdd = 2;
        break;
      case "3 سنوات":
        yearsToAdd = 3;
        break;
      case "4 سنوات":
        yearsToAdd = 4;
        break;
      case "5 سنوات":
        yearsToAdd = 5;
        break;
      default:
        yearsToAdd = 1;
        break;
    }

    if (_useHijri) {
      final h = _parseHijri(_contractDateController.text);
      if (h != null) {
        final end = HijriCalendar()
          ..hDay = h.hDay
          ..hMonth = h.hMonth
          ..hYear = h.hYear + yearsToAdd;
        _endDateController.text = _hijriToString(end);
      } else {
        _endDateController.clear();
      }
    } else {
      final parts = _contractDateController.text.split('-');
      if (parts.length == 3) {
        try {
          final newDate = DateTime(int.parse(parts[0]) + yearsToAdd,
              int.parse(parts[1]), int.parse(parts[2]));
          _endDateController.text = DateFormat('yyyy-MM-dd').format(newDate);
        } catch (_) {
          _endDateController.clear();
        }
      }
    }
  }

  void _distributeRentAmount() {
    if (_amountControllers.isEmpty) return;
    final text = _rentAmountController.text.trim();
    if (text.isEmpty) return;
    final total = int.tryParse(text);
    if (total == null) return;
    final count = _amountControllers.length;
    if (count == 0) return;
    final base = total ~/ count;
    final rem = total % count;
    for (int i = 0; i < count; i++) {
      final amount = (base + (i < rem ? 1 : 0)).toString();
      _amountControllers[i].text = amount;
      _installments[i]['amount'] = amount;
    }
    setState(() {});
  }

  // آخر مبلغ إيجار وُزّع على الدفعات
  String _lastRentAmount = '';

  void _onRentAmountChanged() {
    // المستمع يعمل أيضاً عند الضغط على الحقل، فلا نعيد التوزيع
    // إلا إذا تغيّر المبلغ فعلاً (حتى لا تضيع المبالغ المعدّلة يدوياً)
    final text = _rentAmountController.text.trim();
    if (text == _lastRentAmount) return;
    _lastRentAmount = text;
    _distributeRentAmount();
  }

  void _autoFillInstallmentDates() {
    if (_contractDateController.text.isEmpty) {
      if (_useHijri) {
        _contractDateController.text = _hijriToString(HijriCalendar.now());
      } else {
        _contractDateController.text =
            DateFormat('yyyy-MM-dd').format(DateTime.now());
      }
    }
    final count = _installments.length;
    if (count == 0) return;

    if (_rentType == "يومي") {
      if (_contractDuration != "بالأيام" || _customDurationValue == null) {
        return;
      }

      if (_useHijri) {
        final base = _parseHijri(_contractDateController.text);
        if (base == null) return;
        int day = base.hDay;
        int month = base.hMonth;
        int year = base.hYear;

        for (int i = 0; i < count; i++) {
          final h = HijriCalendar()
            ..hDay = day
            ..hMonth = month
            ..hYear = year;
          final str = _hijriToString(h);
          _installments[i]['dueDate'] = str;
          _dateControllers[i].text = str;

          day++;
          final daysInMonth = _hijriDaysInMonth(year, month);
          if (day > daysInMonth) {
            day = 1;
            month++;
            if (month > 12) {
              month = 1;
              year++;
            }
          }
        }
      } else {
        final parts = _contractDateController.text.split('-');
        if (parts.length != 3) return;
        try {
          final base = DateTime(
              int.parse(parts[0]), int.parse(parts[1]), int.parse(parts[2]));
          for (int i = 0; i < count; i++) {
            final date = base.add(Duration(days: i));
            final str = DateFormat('yyyy-MM-dd').format(date);
            _installments[i]['dueDate'] = str;
            _dateControllers[i].text = str;
          }
        } catch (_) {}
      }
      setState(() {});
      return;
    }

    int monthsInterval;
    switch (_rentType) {
      case "شهري":
        monthsInterval = 1;
        break;
      case "ربع سنوي":
        monthsInterval = 3;
        break;
      case "ثلث سنوي":
        monthsInterval = 4;
        break;
      case "نصف سنوي":
        monthsInterval = 6;
        break;
      default:
        monthsInterval = 12;
        break;
    }
    if (_useHijri) {
      final base = _parseHijri(_contractDateController.text);
      if (base == null) return;
      for (int i = 0; i < count; i++) {
        int totalMonths = base.hMonth - 1 + (i * monthsInterval);
        int year = base.hYear + (totalMonths ~/ 12);
        int month = (totalMonths % 12) + 1;
        int day = base.hDay;
        final maxDay = _hijriDaysInMonth(year, month);
        if (day > maxDay) day = maxDay;
        final h = HijriCalendar()
          ..hDay = day
          ..hMonth = month
          ..hYear = year;
        final str = _hijriToString(h);
        _installments[i]['dueDate'] = str;
        _dateControllers[i].text = str;
      }
    } else {
      final parts = _contractDateController.text.split('-');
      if (parts.length != 3) return;
      try {
        final base = DateTime(
            int.parse(parts[0]), int.parse(parts[1]), int.parse(parts[2]));
        for (int i = 0; i < count; i++) {
          int totalMonths = (base.month - 1) + (i * monthsInterval);
          int year = base.year + (totalMonths ~/ 12);
          int month = (totalMonths % 12) + 1;
          int day = base.day;
          final daysInMonth = DateUtils.getDaysInMonth(year, month);
          if (day > daysInMonth) day = daysInMonth;
          final str =
              DateFormat('yyyy-MM-dd').format(DateTime(year, month, day));
          _installments[i]['dueDate'] = str;
          _dateControllers[i].text = str;
        }
      } catch (_) {}
    }
    setState(() {});
  }

  int _getInstallmentsCount() {
    switch (_rentType) {
      case "يومي":
        if (_contractDuration == "بالأيام" && _customDurationValue != null) {
          return _customDurationValue!;
        }
        return 1;
      case "شهري":
        if (_contractDuration == "بالأشهر" && _customDurationValue != null) {
          return _customDurationValue!;
        }
        return 12;
      case "ربع سنوي":
        if (_contractDuration == "بالأشهر" && _customDurationValue != null) {
          return (_customDurationValue! / 3).ceil();
        }
        return 4;
      case "ثلث سنوي":
        if (_contractDuration == "بالأشهر" && _customDurationValue != null) {
          return (_customDurationValue! / 4).ceil();
        }
        return 3;
      case "نصف سنوي":
        if (_contractDuration == "بالأشهر" && _customDurationValue != null) {
          return (_customDurationValue! / 6).ceil();
        }
        return 2;
      default:
        return 1;
    }
  }

  void _updateInstallmentsByRentType() {
    for (final c in _dateControllers) c.dispose();
    for (final c in _amountControllers) c.dispose();
    _dateControllers.clear();
    _amountControllers.clear();
    final count = _getInstallmentsCount();
    _installments = List.generate(
        count, (_) => {'dueDate': '', 'amount': '', 'isPaid': false});
    for (int i = 0; i < count; i++) {
      _dateControllers.add(TextEditingController());
      _amountControllers.add(TextEditingController());
    }
    _distributeRentAmount();
    _autoFillInstallmentDates();
    setState(() {});
  }

  void _addInstallment() {
    _installments.add({'dueDate': '', 'amount': '', 'isPaid': false});
    _dateControllers.add(TextEditingController());
    _amountControllers.add(TextEditingController());
    _distributeRentAmount();
    setState(() {});
  }

  void _removeInstallment(int index) {
    if (_installments.length > 1) {
      _installments.removeAt(index);
      _dateControllers[index].dispose();
      _dateControllers.removeAt(index);
      _amountControllers[index].dispose();
      _amountControllers.removeAt(index);
      _distributeRentAmount();
      setState(() {});
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text("لا يمكن حذف القسط الوحيد المتبقي"),
            backgroundColor: Colors.orange),
      );
    }
  }

  Future<int?> _showDurationInputDialog(String type) async {
    final controller = TextEditingController();

    return showDialog<int>(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          backgroundColor: _C.whiteCard,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
          title: Text(
            type == "بالأيام" ? "إدخال عدد الأيام" : "إدخال عدد الأشهر",
            textAlign: TextAlign.right,
            style: const TextStyle(
              fontWeight: FontWeight.w700,
              color: _C.textDark,
            ),
          ),
          content: TextField(
            controller: controller,
            keyboardType: TextInputType.number,
            textAlign: TextAlign.right,
            decoration: InputDecoration(
              hintText: type == "بالأيام" ? "مثال: 30" : "مثال: 6",
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text("إلغاء"),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: _C.goldPrimary,
                foregroundColor: _C.goldText,
              ),
              onPressed: () {
                final value = int.tryParse(controller.text.trim());
                if (value == null || value <= 0) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text("يرجى إدخال رقم صحيح أكبر من صفر"),
                      backgroundColor: Colors.red,
                    ),
                  );
                  return;
                }
                Navigator.pop(ctx, value);
              },
              child: const Text("حفظ"),
            ),
          ],
        );
      },
    );
  }

  // ── منتقي التاريخ الهجري ──────────────────
  Future<HijriCalendar?> _showHijriDatePicker(
      {HijriCalendar? initialDate}) async {
    final initial = initialDate ?? HijriCalendar.now();
    int selYear = initial.hYear;
    int selMonth = initial.hMonth;
    int selDay = initial.hDay;

    return showDialog<HijriCalendar>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDS) {
          int daysInMonth = _hijriDaysInMonth(selYear, selMonth);
          if (selDay > daysInMonth) selDay = daysInMonth;
          return AlertDialog(
            backgroundColor: _C.whiteCard,
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
            title: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(7),
                  decoration: BoxDecoration(
                    color: _C.goldPrimary.withOpacity(0.12),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(Icons.calendar_month,
                      color: _C.goldPrimary, size: 20),
                ),
                const SizedBox(width: 8),
                const Text("اختر التاريخ الهجري",
                    style: TextStyle(
                        color: _C.textDark,
                        fontWeight: FontWeight.w700,
                        fontSize: 16)),
              ],
            ),
            content: SizedBox(
              width: 300,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(children: [
                      const Text("السنة:",
                          style: TextStyle(
                              fontWeight: FontWeight.bold, color: _C.textDark)),
                      const SizedBox(width: 8),
                      Expanded(
                        child: DropdownButton<int>(
                          isExpanded: true,
                          value: selYear,
                          items: List.generate(
                              200,
                              (i) => DropdownMenuItem(
                                  value: 1340 + i, child: Text("${1340 + i}"))),
                          onChanged: (v) {
                            if (v != null) setDS(() => selYear = v);
                          },
                        ),
                      ),
                    ]),
                    const SizedBox(height: 8),
                    Row(children: [
                      const Text("الشهر:",
                          style: TextStyle(
                              fontWeight: FontWeight.bold, color: _C.textDark)),
                      const SizedBox(width: 8),
                      Expanded(
                        child: DropdownButton<int>(
                          isExpanded: true,
                          value: selMonth,
                          items: List.generate(
                              12,
                              (i) => DropdownMenuItem(
                                  value: i + 1, child: Text(_hijriMonths[i]))),
                          onChanged: (v) {
                            if (v != null) setDS(() => selMonth = v);
                          },
                        ),
                      ),
                    ]),
                    const SizedBox(height: 8),
                    const Text("اليوم:",
                        style: TextStyle(
                            fontWeight: FontWeight.bold, color: _C.textDark)),
                    const SizedBox(height: 6),
                    GridView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      gridDelegate:
                          const SliverGridDelegateWithFixedCrossAxisCount(
                              crossAxisCount: 7,
                              childAspectRatio: 1,
                              mainAxisSpacing: 4,
                              crossAxisSpacing: 4),
                      itemCount: daysInMonth,
                      itemBuilder: (_, i) {
                        final day = i + 1;
                        final isSelected = day == selDay;
                        return GestureDetector(
                          onTap: () => setDS(() => selDay = day),
                          child: Container(
                            decoration: BoxDecoration(
                              color:
                                  isSelected ? _C.goldPrimary : _C.surfaceGray,
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Center(
                                child: Text("$day",
                                    style: TextStyle(
                                      color: isSelected
                                          ? _C.goldText
                                          : _C.textDark,
                                      fontWeight: isSelected
                                          ? FontWeight.bold
                                          : FontWeight.normal,
                                    ))),
                          ),
                        );
                      },
                    ),
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text("إلغاء",
                    style: TextStyle(
                        color: _C.textSub, fontWeight: FontWeight.w600)),
              ),
              GestureDetector(
                onTap: () {
                  final result = HijriCalendar()
                    ..hDay = selDay
                    ..hMonth = selMonth
                    ..hYear = selYear;
                  Navigator.pop(ctx, result);
                },
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 18, vertical: 9),
                  decoration: BoxDecoration(
                      color: _C.goldPrimary,
                      borderRadius: BorderRadius.circular(10)),
                  child: const Text("اختيار",
                      style: TextStyle(
                          color: _C.goldText, fontWeight: FontWeight.w700)),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _selectContractDate() async {
    if (_useHijri) {
      final picked = await _showHijriDatePicker(
          initialDate: _parseHijri(_contractDateController.text));
      if (picked != null)
        setState(() {
          _contractDateController.text = _hijriToString(picked);
          _updateEndDate();
          // ✅ تواريخ الدفعات تتبع تاريخ العقد تلقائياً
          _autoFillInstallmentDates();
        });
    } else {
      final picked = await showDatePicker(
        context: context,
        initialDate: DateTime.now(),
        firstDate: DateTime(2000),
        lastDate: DateTime(2100),
        locale: const Locale('ar', 'SA'),
      );
      if (picked != null) {
        _contractDateController.text = DateFormat('yyyy-MM-dd').format(picked);
        _updateEndDate();
        // ✅ تواريخ الدفعات تتبع تاريخ العقد تلقائياً
        _autoFillInstallmentDates();
      }
    }
  }

  Future<void> _selectInstallmentDate(int index) async {
    if (_useHijri) {
      final picked = await _showHijriDatePicker(
          initialDate: _parseHijri(_installments[index]['dueDate'] ?? ''));
      if (picked != null)
        setState(() {
          final str = _hijriToString(picked);
          _installments[index]['dueDate'] = str;
          _dateControllers[index].text = str;
        });
    } else {
      final picked = await showDatePicker(
        context: context,
        initialDate: DateTime.now(),
        firstDate: DateTime(2000),
        lastDate: DateTime(2100),
        locale: const Locale('ar', 'SA'),
      );
      if (picked != null)
        setState(() {
          final str = DateFormat('yyyy-MM-dd').format(picked);
          _installments[index]['dueDate'] = str;
          _dateControllers[index].text = str;
        });
    }
  }

  Future<void> _saveContract() async {
    if (!_formKey.currentState!.validate()) return;
    if (_rentType == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text("اختر نوع الإيجار"), backgroundColor: Colors.red));
      return;
    }
    if (_contractDuration == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text("اختر مدة العقد"), backgroundColor: Colors.red));
      return;
    }
    if (_contractDateController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text("يرجى تعبئة تاريخ العقد"),
          backgroundColor: Colors.red));
      return;
    }
    if (!_installments.every((inst) => inst['dueDate'].isNotEmpty)) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text("يرجى تعبئة جميع تواريخ الاستحقاق"),
          backgroundColor: Colors.red));
      return;
    }

    setState(() => _isLoading = true);
    try {
      final apartmentDoc = await FirebaseFirestore.instance
          .collection('apartments')
          .doc(widget.apartmentId)
          .get();
      final propertyId = apartmentDoc['propertyId'];
      final propertyDoc = await FirebaseFirestore.instance
          .collection('properties')
          .doc(propertyId)
          .get();

      final ownerName = propertyDoc['ownerName'] ?? '';
      final ownerPhone = propertyDoc['phone'] ?? '';
      final city = propertyDoc['city'] ?? '';
      final district = propertyDoc['district'] ?? '';
      final propertyName = propertyDoc['city'] ?? '';
      final apartmentNumber = apartmentDoc['apartmentNumber'] ?? '';
      final floor = apartmentDoc['floor'] ?? '';

      await FirebaseFirestore.instance.collection('contracts').add({
        'apartmentId': widget.apartmentId,
        'propertyId': propertyId,
        'userId': _userId,
        'contractNumber': _contractNumberController.text.trim(),
        'tenantName': _tenantNameController.text.trim(),
        'rentAmount': _rentAmountController.text.trim(),
        'rentType': _rentType,
        'contractDate': _contractDateController.text.trim(),
        'contractDuration': _contractDuration,
        'customDurationValue': _customDurationValue,
        'customDurationUnit': _customDurationUnit,
        'endDate': _endDateController.text.trim(),
        'phone': formatSaudiPhone(_phoneController.text),
        'notes': _joinNotes(),
        'noteItems': List<String>.from(_noteItems),
        'calendarType': _useHijri ? 'hijri' : 'gregorian',
        'installments': _installments,
        'createdAt': FieldValue.serverTimestamp(),
        'status': 'active',
        'ownerName': ownerName,
        'ownerPhone': ownerPhone,
        'city': city,
        'district': district,
        'propertyName': propertyName,
        'apartmentNumber': apartmentNumber,
        'floor': floor,
      });

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text("تم تسكين المستأجر بنجاح"),
            backgroundColor: Colors.green));
        Navigator.pop(context, true);
      }
    } catch (e) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text("خطأ: $e"), backgroundColor: Colors.red));
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  // ══════════════════════════════════════════
  //  واجهة المستخدم
  // ══════════════════════════════════════════
  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.of(context).size.width;
    final bool isMobile = screenWidth < 700;
    final double hPadding = isMobile
        ? 14
        : screenWidth < 1100
            ? 24
            : 40;
    final double maxWidth = isMobile ? screenWidth : 1200;

    return Scaffold(
      backgroundColor: _C.whiteBg,
      appBar: PreferredSize(
        preferredSize: const Size.fromHeight(62),
        child: Container(
          decoration: BoxDecoration(
            color: _C.whiteCard,
            border: const Border(
                bottom: BorderSide(color: _C.borderGray, width: 1)),
            boxShadow: [
              BoxShadow(
                  color: Colors.black.withOpacity(0.06),
                  blurRadius: 10,
                  offset: const Offset(0, 3))
            ],
          ),
          child: SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 1200),
                  child: Row(
                    textDirection: Directionality.of(context),
                    children: [
                      GestureDetector(
                        onTap: () => Navigator.pop(context),
                        child: Container(
                          padding: const EdgeInsets.all(9),
                          decoration: BoxDecoration(
                            color: _C.surfaceGray,
                            borderRadius: BorderRadius.circular(11),
                            border: Border.all(color: _C.borderGray),
                          ),
                          child: const Icon(Icons.arrow_back_ios_new_rounded,
                              color: _C.textBody, size: 17),
                        ),
                      ),
                      const SizedBox(width: 14),
                      const Expanded(
                        child: Text("تسكين مستأجر جديد",
                            textAlign: TextAlign.right,
                            style: TextStyle(
                                color: _C.textDark,
                                fontSize: 20,
                                fontWeight: FontWeight.w800)),
                      ),
                      Container(
                        padding: const EdgeInsets.all(9),
                        decoration: BoxDecoration(
                          color: _C.goldPrimary,
                          borderRadius: BorderRadius.circular(11),
                          boxShadow: [
                            BoxShadow(
                                color: _C.goldPrimary.withOpacity(0.35),
                                blurRadius: 10)
                          ],
                        ),
                        child: const Icon(Icons.assignment_add,
                            color: _C.goldText, size: 19),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
      body: SafeArea(
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: hPadding, vertical: 12),
          child: Form(
            key: _formKey,
            child: Center(
              child: ConstrainedBox(
                constraints: BoxConstraints(maxWidth: maxWidth),
                child: ListView(
                  physics: const BouncingScrollPhysics(),
                  children: [
                    // ── بطاقة الفورم ──
                    Container(
                      decoration: BoxDecoration(
                        color: _C.whiteCard,
                        borderRadius: BorderRadius.circular(22),
                        border: Border.all(color: _C.borderGray),
                        boxShadow: [
                          BoxShadow(
                              color: Colors.black.withOpacity(0.06),
                              blurRadius: 18,
                              offset: const Offset(0, 6))
                        ],
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(20),
                        child: Column(
                          children: [
                            // رأس البطاقة
                            Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: _C.goldPrimary,
                                borderRadius: BorderRadius.circular(14),
                                boxShadow: [
                                  BoxShadow(
                                      color: _C.goldPrimary.withOpacity(0.35),
                                      blurRadius: 12)
                                ],
                              ),
                              child: const Icon(Icons.assignment_add,
                                  size: 32, color: _C.goldText),
                            ),
                            const SizedBox(height: 10),
                            const Text("إضافة عقد إيجار",
                                style: TextStyle(
                                    fontSize: 20,
                                    fontWeight: FontWeight.w800,
                                    color: _C.textDark)),
                            const SizedBox(height: 4),
                            const Divider(color: _C.borderGray, thickness: 1),
                            const SizedBox(height: 16),

                            // الحقول: عمود على الجوال وعمودان على الشاشات الكبيرة
                            FormGrid(
                              children: [
                                // رقم العقد
                                _buildField(
                                    controller: _contractNumberController,
                                    label: "رقم العقد",
                                    icon: Icons.numbers,
                                    validator: (v) =>
                                        v == null || v.isEmpty ? "مطلوب" : null),

                                // مدة العقد
                                Column(
                                  children: [
                                    _buildDropdown<String>(
                                      label: "مدة العقد",
                                      icon: Icons.timer,
                                      value: _contractDuration,
                                      items: const [
                                        "سنة",
                                        "سنتين",
                                        "3 سنوات",
                                        "4 سنوات",
                                        "5 سنوات",
                                        "بالأيام",
                                        "بالأشهر"
                                      ],
                                      onChanged: (v) async {
                                        if (v == null) return;
                                        if (v == "بالأيام" || v == "بالأشهر") {
                                          final value =
                                              await _showDurationInputDialog(v);
                                          if (value != null && value > 0) {
                                            setState(() {
                                              _contractDuration = v;
                                              _customDurationValue = value;
                                              _customDurationUnit =
                                                  v == "بالأيام" ? "days" : "months";
                                              _updateEndDate();
                                              _updateInstallmentsByRentType();
                                            });
                                          }
                                        } else {
                                          setState(() {
                                            _contractDuration = v;
                                            _customDurationValue = null;
                                            _customDurationUnit = null;
                                            _updateEndDate();
                                            _updateInstallmentsByRentType();
                                          });
                                        }
                                      },
                                      validator: (v) =>
                                          v == null ? "اختر مدة العقد" : null,
                                    ),
                                    if ((_contractDuration == "بالأيام" ||
                                            _contractDuration == "بالأشهر") &&
                                        _customDurationValue != null)
                                      Padding(
                                        padding: const EdgeInsets.only(top: 8),
                                        child: Align(
                                          alignment: Alignment.centerRight,
                                          child: Text(
                                            _contractDuration == "بالأيام"
                                                ? "المدة المحددة: $_customDurationValue يوم"
                                                : "المدة المحددة: $_customDurationValue شهر",
                                            style: const TextStyle(
                                              color: _C.textSub,
                                              fontWeight: FontWeight.w600,
                                              fontSize: 13,
                                            ),
                                          ),
                                        ),
                                      ),
                                  ],
                                ),

                                // اسم المستأجر
                                _buildField(
                                    controller: _tenantNameController,
                                    label: "اسم المستأجر",
                                    icon: Icons.person,
                                    validator: (v) =>
                                        v == null || v.isEmpty ? "مطلوب" : null),

                                // الإيجار الأساسي
                                _buildField(
                                    controller: _rentAmountController,
                                    label: "الإيجار الأساسي",
                                    icon: Icons.money,
                                    keyboardType: TextInputType.number,
                                    validator: (v) =>
                                        v == null || v.isEmpty ? "مطلوب" : null),

                                // نوع الإيجار
                                _buildDropdown<String>(
                                  label: "نوع الإيجار",
                                  icon: Icons.trending_up,
                                  value: _rentType,
                                  items: const [
                                    "سنوي",
                                    "نصف سنوي",
                                    "ربع سنوي",
                                    "ثلث سنوي",
                                    "شهري",
                                    "يومي"
                                  ],
                                  onChanged: (v) => setState(() {
                                    _rentType = v;
                                    _updateInstallmentsByRentType();
                                  }),
                                  validator: (v) =>
                                      v == null ? "اختر نوع الإيجار" : null,
                                ),

                                // اختيار التقويم
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 14, vertical: 12),
                                  decoration: BoxDecoration(
                                    color: _C.surfaceGray,
                                    borderRadius: BorderRadius.circular(14),
                                    border: Border.all(color: _C.borderGray),
                                  ),
                                  child: isMobile
                                      ? Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            const Row(children: [
                                              Icon(Icons.date_range,
                                                  color: _C.goldPrimary),
                                              SizedBox(width: 8),
                                              Text("نوع التقويم",
                                                  style: TextStyle(
                                                      fontWeight: FontWeight.w700,
                                                      fontSize: 15,
                                                      color: _C.textBody)),
                                            ]),
                                            const SizedBox(height: 12),
                                            SizedBox(
                                              width: double.infinity,
                                              child: _buildSegmentedCalendar(),
                                            ),
                                          ],
                                        )
                                      : Row(children: [
                                          const Icon(Icons.date_range,
                                              color: _C.goldPrimary),
                                          const SizedBox(width: 8),
                                          const Expanded(
                                              child: Text("التقويم المستخدم للعقد",
                                                  style: TextStyle(
                                                      fontWeight: FontWeight.w600,
                                                      color: _C.textBody))),
                                          _buildSegmentedCalendar(),
                                        ]),
                                ),

                                // تاريخ العقد
                                _buildField(
                                  controller: _contractDateController,
                                  label: _useHijri
                                      ? "تاريخ العقد (هجري)"
                                      : "تاريخ العقد (ميلادي)",
                                  icon: Icons.calendar_today,
                                  readOnly: true,
                                  onTap: _selectContractDate,
                                  suffixIcon: IconButton(
                                      icon: const Icon(Icons.edit_calendar,
                                          color: _C.goldPrimary),
                                      onPressed: _selectContractDate),
                                  validator: (v) =>
                                      v == null || v.isEmpty ? "مطلوب" : null,
                                ),

                                // تاريخ الانتهاء
                                _buildField(
                                  controller: _endDateController,
                                  label: _useHijri
                                      ? "تاريخ الانتهاء (هجري)"
                                      : "تاريخ الانتهاء (ميلادي)",
                                  icon: Icons.event_rounded,
                                  readOnly: true,
                                  filled: true,
                                  fillColor: _C.surfaceGray,
                                ),
                              ],
                            ),
                            const SizedBox(height: 18),

                            // ── قسم الأقساط ──
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                GestureDetector(
                                  onTap: _addInstallment,
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 12, vertical: 7),
                                    decoration: BoxDecoration(
                                      color: _C.goldPrimary.withOpacity(0.12),
                                      borderRadius: BorderRadius.circular(10),
                                      border: Border.all(
                                          color:
                                              _C.goldPrimary.withOpacity(0.35)),
                                    ),
                                    child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: const [
                                          Icon(Icons.add_circle,
                                              color: _C.goldPrimary, size: 18),
                                          SizedBox(width: 4),
                                          Text("إضافة قسط",
                                              style: TextStyle(
                                                  color: _C.goldPrimary,
                                                  fontWeight: FontWeight.w700,
                                                  fontSize: 13)),
                                        ]),
                                  ),
                                ),
                                const Text("تواريخ الاستحقاق والأقساط",
                                    style: TextStyle(
                                        fontSize: 16,
                                        fontWeight: FontWeight.w800,
                                        color: _C.textDark)),
                              ],
                            ),
                            const SizedBox(height: 10),

                            // قائمة الأقساط
                            FormGrid(
                              minItemWidth: 320,
                              maxColumns: 3,
                              children: List.generate(_installments.length, (index) {
                                return Container(
                                  decoration: BoxDecoration(
                                    color: _C.surfaceGray,
                                    borderRadius: BorderRadius.circular(14),
                                    border: Border.all(color: _C.borderGray),
                                  ),
                                  child: Padding(
                                    padding: EdgeInsets.all(isMobile ? 10 : 14),
                                    child: Column(
                                      children: [
                                        Row(
                                          children: [
                                            Container(
                                              width: 40,
                                              height: 40,
                                              decoration: BoxDecoration(
                                                color: _C.goldPrimary,
                                                borderRadius:
                                                    BorderRadius.circular(20),
                                              ),
                                              child: Center(
                                                  child: Text("${index + 1}",
                                                      style: const TextStyle(
                                                          fontWeight:
                                                              FontWeight.bold,
                                                          color: _C.goldText))),
                                            ),
                                            const SizedBox(width: 12),
                                            Expanded(
                                              child: TextFormField(
                                                controller:
                                                    _dateControllers[index],
                                                decoration: InputDecoration(
                                                  labelText:
                                                      "تاريخ الاستحقاق ${index + 1}",
                                                  labelStyle: const TextStyle(
                                                      color: _C.textSub,
                                                      fontSize: 13),
                                                  hintText: _useHijri
                                                      ? "dd/mm/yyyy هجري"
                                                      : "yyyy-MM-dd ميلادي",
                                                  filled: true,
                                                  fillColor: _C.whiteCard,
                                                  enabledBorder: OutlineInputBorder(
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                              12),
                                                      borderSide:
                                                          const BorderSide(
                                                              color: _C
                                                                  .borderGray)),
                                                  focusedBorder:
                                                      OutlineInputBorder(
                                                          borderRadius:
                                                              BorderRadius
                                                                  .circular(12),
                                                          borderSide:
                                                              const BorderSide(
                                                                  color: _C
                                                                      .goldPrimary,
                                                                  width: 1.5)),
                                                  border: OutlineInputBorder(
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                              12)),
                                                  suffixIcon: IconButton(
                                                    icon: const Icon(
                                                        Icons.calendar_today,
                                                        color: _C.goldPrimary,
                                                        size: 18),
                                                    onPressed: () =>
                                                        _selectInstallmentDate(
                                                            index),
                                                  ),
                                                ),
                                                readOnly: true,
                                                onTap: () =>
                                                    _selectInstallmentDate(
                                                        index),
                                                validator: (v) =>
                                                    (v == null || v.isEmpty)
                                                        ? "مطلوب"
                                                        : null,
                                              ),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 10),
                                        Row(
                                          children: [
                                            Expanded(
                                              child: TextFormField(
                                                controller:
                                                    _amountControllers[index],
                                                decoration: InputDecoration(
                                                  labelText: "المبلغ",
                                                  labelStyle: const TextStyle(
                                                      color: _C.textSub,
                                                      fontSize: 13),
                                                  filled: true,
                                                  fillColor: _C.whiteCard,
                                                  enabledBorder: OutlineInputBorder(
                                                      borderRadius:
                                                          const BorderRadius
                                                              .all(
                                                              Radius.circular(
                                                                  12)),
                                                      borderSide:
                                                          const BorderSide(
                                                              color: _C
                                                                  .borderGray)),
                                                  focusedBorder:
                                                      OutlineInputBorder(
                                                          borderRadius:
                                                              BorderRadius
                                                                  .circular(12),
                                                          borderSide:
                                                              const BorderSide(
                                                                  color: _C
                                                                      .goldPrimary,
                                                                  width: 1.5)),
                                                  border:
                                                      const OutlineInputBorder(
                                                          borderRadius:
                                                              BorderRadius.all(
                                                                  Radius
                                                                      .circular(
                                                                          12))),
                                                  prefixIcon: const Icon(
                                                      Icons.attach_money,
                                                      color: _C.goldPrimary),
                                                ),
                                                style: const TextStyle(
                                                    color: _C.textDark,
                                                    fontWeight:
                                                        FontWeight.w600),
                                                keyboardType:
                                                    TextInputType.number,
                                                onChanged: (val) =>
                                                    _installments[index]
                                                        ['amount'] = val,
                                                validator: (v) =>
                                                    (v == null || v.isEmpty)
                                                        ? "مطلوب"
                                                        : null,
                                              ),
                                            ),
                                            const SizedBox(width: 10),
                                            GestureDetector(
                                              onTap: () =>
                                                  _removeInstallment(index),
                                              child: Container(
                                                padding:
                                                    const EdgeInsets.all(10),
                                                decoration: BoxDecoration(
                                                  color: _C.redAccent
                                                      .withOpacity(0.09),
                                                  borderRadius:
                                                      BorderRadius.circular(11),
                                                  border: Border.all(
                                                      color: _C.redAccent
                                                          .withOpacity(0.25)),
                                                ),
                                                child: const Icon(
                                                    Icons.delete_outline,
                                                    color: _C.redAccent,
                                                    size: 20),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ),
                                );
                              }),
                            ),
                            const SizedBox(height: 12),

                            // الجوال
                            _buildField(
                                controller: _phoneController,
                                label: "الجوال",
                                icon: Icons.phone,
                                keyboardType: TextInputType.phone,
                                validator: (v) =>
                                    v == null || v.isEmpty ? "مطلوب" : null),
                            const SizedBox(height: 12),

                            // ملاحظات
                            _buildNotesSection(),
                          ],
                        ),
                      ),
                    ),

                    const SizedBox(height: 20),

                    // ── زر الحفظ ──
                    Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 560),
                        child: _isLoading
                            ? const Center(
                                child: CircularProgressIndicator(
                                    color: _C.goldPrimary, strokeWidth: 2.5))
                            : GestureDetector(
                                onTap: _saveContract,
                                child: Container(
                                  height: 54,
                                  decoration: BoxDecoration(
                                    color: _C.goldPrimary,
                                    borderRadius: BorderRadius.circular(14),
                                    boxShadow: [
                                      BoxShadow(
                                          color: _C.goldPrimary.withOpacity(0.40),
                                          blurRadius: 16,
                                          offset: const Offset(0, 6))
                                    ],
                                  ),
                                  child: Row(
                                      mainAxisAlignment: MainAxisAlignment.center,
                                      children: const [
                                        Icon(Icons.save_rounded,
                                            color: _C.goldText, size: 20),
                                        SizedBox(width: 8),
                                        Text("حفظ العقد",
                                            style: TextStyle(
                                                color: _C.goldText,
                                                fontSize: 17,
                                                fontWeight: FontWeight.w800)),
                                      ]),
                                ),
                              ),
                      ),
                    ),
                    const SizedBox(height: 16),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  // ── SegmentedButton مشترك ──────────────────
  Widget _buildSegmentedCalendar() {
    return SegmentedButton<bool>(
      segments: const [
        ButtonSegment(value: false, label: Text("ميلادي")),
        ButtonSegment(value: true, label: Text("هجري")),
      ],
      selected: {_useHijri},
      onSelectionChanged: (s) => setState(() {
        _useHijri = s.first;
        _setDefaultContractDate();
        _autoFillInstallmentDates();
      }),
      style: ButtonStyle(
        backgroundColor: WidgetStateProperty.resolveWith((states) =>
            states.contains(WidgetState.selected)
                ? _C.goldPrimary
                : _C.whiteCard),
        foregroundColor: WidgetStateProperty.resolveWith((states) =>
            states.contains(WidgetState.selected) ? _C.goldText : _C.textBody),
        visualDensity: const VisualDensity(horizontal: -2, vertical: -2),
      ),
    );
  }

  // ── حقل نص موحد ───────────────────────────
  // ─── بنود الملاحظات ──────────────────────────
  static const _suggestedNotes = [
    'رقم عداد الكهرباء: ',
    'رقم عداد الماء: ',
    'يلتزم المستأجر بسداد فواتير الكهرباء والمياه',
    'يُمنع التأجير من الباطن',
    'يلتزم المستأجر بالمحافظة على العين المؤجرة',
    'يُمنع إجراء أي تعديلات دون موافقة المالك',
    'يتم تسليم العين بنفس الحالة عند انتهاء العقد',
    'الإشعار بعدم التجديد قبل شهر من انتهاء العقد',
  ];

  String _joinNotes() {
    final items = _noteItems.where((e) => e.trim().isNotEmpty).toList();
    return List.generate(items.length, (i) => '${i + 1}- ${items[i]}')
        .join('\n');
  }

  Future<void> _showNoteDialog({int? index}) async {
    final ctrl =
        TextEditingController(text: index != null ? _noteItems[index] : '');
    final result = await showDialog<String>(
      context: context,
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: StatefulBuilder(
          builder: (ctx, setD) => AlertDialog(
            backgroundColor: _C.whiteCard,
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
            title: Row(
              children: [
                const Icon(Icons.playlist_add, color: _C.goldPrimary),
                const SizedBox(width: 8),
                Text(index == null ? 'إضافة بند' : 'تعديل البند',
                    style: const TextStyle(
                        color: _C.textDark,
                        fontSize: 17,
                        fontWeight: FontWeight.bold)),
              ],
            ),
            content: SizedBox(
              width: 420,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TextField(
                      controller: ctrl,
                      autofocus: true,
                      minLines: 2,
                      maxLines: 5,
                      style: const TextStyle(color: _C.textDark),
                      decoration: InputDecoration(
                        hintText: 'اكتب نص البند...',
                        hintStyle: const TextStyle(color: _C.textSub),
                        filled: true,
                        fillColor: _C.surfaceGray,
                        border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: BorderSide.none),
                        focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide:
                                const BorderSide(color: _C.goldPrimary)),
                      ),
                    ),
                    if (index == null) ...[
                      const SizedBox(height: 14),
                      const Text('بنود مقترحة:',
                          style: TextStyle(
                              color: _C.textSub,
                              fontSize: 12,
                              fontWeight: FontWeight.w600)),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: _suggestedNotes
                            .where((s) =>
                                !_noteItems.any((n) => n.startsWith(s.trim())))
                            .map((s) => ActionChip(
                                  label: Text(s,
                                      style: const TextStyle(
                                          fontSize: 11.5, color: _C.goldText)),
                                  backgroundColor:
                                      _C.goldPrimary.withOpacity(0.08),
                                  side: BorderSide(
                                      color: _C.goldPrimary.withOpacity(0.3)),
                                  onPressed: () => setD(() {
                                    ctrl.text = s;
                                    ctrl.selection = TextSelection.collapsed(
                                        offset: s.length);
                                  }),
                                ))
                            .toList(),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('إلغاء', style: TextStyle(color: _C.textSub)),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: _C.goldPrimary,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10)),
                ),
                onPressed: () {
                  final t = ctrl.text.trim();
                  if (t.isEmpty) return;
                  Navigator.pop(ctx, t);
                },
                child: const Text('حفظ'),
              ),
            ],
          ),
        ),
      ),
    );
    ctrl.dispose();
    if (result == null) return;
    setState(() {
      if (index == null) {
        _noteItems.add(result);
      } else {
        _noteItems[index] = result;
      }
    });
  }

  void _deleteNote(int index) {
    final removed = _noteItems[index];
    setState(() => _noteItems.removeAt(index));
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: const Text('تم حذف البند'),
        action: SnackBarAction(
          label: 'تراجع',
          textColor: _C.goldPrimary,
          onPressed: () => setState(() =>
              _noteItems.insert(index.clamp(0, _noteItems.length), removed)),
        ),
      ));
  }

  Widget _buildNotesSection() {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: _C.surfaceGray,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _C.borderGray),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Icon(Icons.note, color: _C.goldPrimary, size: 20),
              const SizedBox(width: 8),
              const Text('ملاحظات وبنود العقد',
                  style: TextStyle(
                      color: _C.textDark,
                      fontWeight: FontWeight.w600,
                      fontSize: 14)),
              const Spacer(),
              if (_noteItems.isNotEmpty)
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(
                    color: _C.goldPrimary.withOpacity(0.15),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text('${_noteItems.length}',
                      style: const TextStyle(
                          color: _C.goldText,
                          fontSize: 12,
                          fontWeight: FontWeight.bold)),
                ),
            ],
          ),
          const SizedBox(height: 10),
          if (_noteItems.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 8),
              child: Text('لا توجد بنود مضافة',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: _C.textSub, fontSize: 12.5)),
            )
          else
            ...List.generate(_noteItems.length, (i) {
              return Container(
                margin: const EdgeInsets.only(bottom: 6),
                decoration: BoxDecoration(
                  color: _C.whiteCard,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: _C.borderGray),
                ),
                child: InkWell(
                  borderRadius: BorderRadius.circular(10),
                  onTap: () => _showNoteDialog(index: i),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(4, 8, 10, 8),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        CircleAvatar(
                          radius: 11,
                          backgroundColor: _C.goldPrimary,
                          child: Text('${i + 1}',
                              style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold)),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.only(top: 2),
                            child: Text(_noteItems[i],
                                style: const TextStyle(
                                    color: _C.textBody,
                                    fontSize: 13.5,
                                    height: 1.4)),
                          ),
                        ),
                        IconButton(
                          visualDensity: VisualDensity.compact,
                          tooltip: 'حذف',
                          icon: const Icon(Icons.delete_outline,
                              color: _C.redAccent, size: 20),
                          onPressed: () => _deleteNote(i),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            }),
          const SizedBox(height: 4),
          OutlinedButton.icon(
            onPressed: () => _showNoteDialog(),
            icon: const Icon(Icons.add, size: 18),
            label: const Text('إضافة بند ملاحظة'),
            style: OutlinedButton.styleFrom(
              foregroundColor: _C.goldText,
              side: const BorderSide(color: _C.goldPrimary),
              padding: const EdgeInsets.symmetric(vertical: 10),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildField({
    required TextEditingController controller,
    required String label,
    required IconData icon,
    bool readOnly = false,
    bool filled = false,
    Color? fillColor,
    int maxLines = 1,
    TextInputType keyboardType = TextInputType.text,
    VoidCallback? onTap,
    Widget? suffixIcon,
    String? Function(String?)? validator,
  }) {
    return TextFormField(
      controller: controller,
      readOnly: readOnly,
      maxLines: maxLines,
      keyboardType: keyboardType,
      onTap: onTap,
      textAlign: TextAlign.right,
      style: const TextStyle(
          color: _C.textDark, fontWeight: FontWeight.w600, fontSize: 15),
      decoration: InputDecoration(
        labelText: label,
        labelStyle: const TextStyle(color: _C.textSub, fontSize: 14),
        prefixIcon: Icon(icon, color: _C.goldPrimary, size: 20),
        suffixIcon: suffixIcon,
        filled: filled,
        fillColor: fillColor ?? (filled ? _C.surfaceGray : null),
        enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: _C.borderGray, width: 1)),
        focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: _C.goldPrimary, width: 1.8)),
        errorBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: _C.redAccent)),
        focusedErrorBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: _C.redAccent, width: 1.5)),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
      ),
      validator: validator,
    );
  }

  // ── Dropdown موحد ──────────────────────────
  Widget _buildDropdown<T>({
    required String label,
    required IconData icon,
    required T? value,
    required List<String> items,
    required void Function(T?) onChanged,
    String? Function(T?)? validator,
  }) {
    return DropdownButtonFormField<T>(
      decoration: InputDecoration(
        labelText: label,
        labelStyle: const TextStyle(color: _C.textSub, fontSize: 14),
        prefixIcon: Icon(icon, color: _C.goldPrimary, size: 20),
        enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: _C.borderGray, width: 1)),
        focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: _C.goldPrimary, width: 1.8)),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
      ),
      dropdownColor: _C.whiteCard,
      value: value,
      style: const TextStyle(
          color: _C.textDark, fontWeight: FontWeight.w600, fontSize: 15),
      items: items
          .map((s) => DropdownMenuItem<T>(value: s as T, child: Text(s)))
          .toList(),
      onChanged: onChanged,
      validator: validator,
    );
  }
}
