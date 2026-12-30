import 'dart:async';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'notification_service.dart';
import 'widgets/app_motion.dart';

class NotificationsPage extends StatefulWidget {
  const NotificationsPage({super.key});

  @override
  State<NotificationsPage> createState() => _NotificationsPageState();
}

class _NotificationsPageState extends State<NotificationsPage> {
  String get _userId => FirebaseAuth.instance.currentUser?.uid ?? '';

  final NotificationService _notificationService = NotificationService();
  final Set<String> _sentNotifications = {};
  // ✅ NotificationService يتحكم بذلك داخلياً

  Timer? _recurringNotificationTimer;
  bool _isRecurringRunning = false;
  List<Map<String, dynamic>> _currentNotifications = [];

  // ✅ flag لمنع إرسال الإشعارات مع كل rebuild
  bool _initialAlertSent = false;

  @override
  void initState() {
    super.initState();
    _notificationService.initialize();
    _startRecurringReminders();
  }

  @override
  void dispose() {
    _stopRecurringReminders();
    super.dispose();
  }

  void _startRecurringReminders() {
    if (_isRecurringRunning) return;
    _isRecurringRunning = true;

    _recurringNotificationTimer = Timer.periodic(
      const Duration(minutes: 2),
      (timer) async {
        if (_currentNotifications.isNotEmpty) {
          await _checkAndSendAlerts(_currentNotifications, isRecurring: true);
        }
      },
    );

    Future.delayed(const Duration(seconds: 2), () async {
      if (!mounted) return;
      if (_currentNotifications.isNotEmpty) {
        await _checkAndSendAlerts(_currentNotifications, isRecurring: true);
      }
    });
  }

  void _stopRecurringReminders() {
    _recurringNotificationTimer?.cancel();
    _isRecurringRunning = false;
  }

  // تحويل التاريخ الهجري -> ميلادي
  DateTime _convertHijriToGregorian(
      int hijriYear, int hijriMonth, int hijriDay) {
    final julianDay = _hijriToJulian(hijriYear, hijriMonth, hijriDay);
    return _julianToGregorian(julianDay);
  }

  int _hijriToJulian(int year, int month, int day) {
    final jd = (11 * year + 3) ~/ 30 +
        354 * year +
        30 * month -
        (month - 1) ~/ 2 +
        day +
        1948440 -
        385;
    return jd;
  }

  DateTime _julianToGregorian(int jd) {
    int L = jd + 68569;
    int N = (4 * L) ~/ 146097;
    L = L - (146097 * N + 3) ~/ 4;
    int I = (4000 * (L + 1)) ~/ 1461001;
    L = L - (1461 * I) ~/ 4 + 31;
    int J = (80 * L) ~/ 2447;
    int day = L - (2447 * J) ~/ 80;
    L = J ~/ 11;
    int month = J + 2 - 12 * L;
    int year = 100 * (N - 49) + I + L;
    return DateTime(year, month, day);
  }

  DateTime _convertToGregorian(dynamic dateValue, String calendarType) {
    try {
      if (calendarType == 'hijri' && dateValue is String) {
        String dateStr = dateValue;
        int hijriYear, hijriMonth, hijriDay;

        if (dateStr.contains('-')) {
          final parts = dateStr.split('-');
          if (parts.length == 3) {
            hijriYear = int.parse(parts[0]);
            hijriMonth = int.parse(parts[1]);
            hijriDay = int.parse(parts[2]);
          } else {
            return DateTime.now();
          }
        } else if (dateStr.contains('/')) {
          final parts = dateStr.split('/');
          if (parts.length == 3) {
            hijriDay = int.parse(parts[0]);
            hijriMonth = int.parse(parts[1]);
            hijriYear = int.parse(parts[2]);
          } else {
            return DateTime.now();
          }
        } else {
          return DateTime.now();
        }

        return _convertHijriToGregorian(hijriYear, hijriMonth, hijriDay);
      }

      if (dateValue is DateTime) return dateValue;
      if (dateValue is String) return DateTime.parse(dateValue);
      return DateTime.now();
    } catch (e) {
      return DateTime.now();
    }
  }

  DateTime _calculateNextDueDate(DateTime contractDate, String rentType) {
    final now = DateTime.now();
    DateTime nextDueDate = contractDate;

    if (rentType == "شهري") {
      while (nextDueDate.isBefore(now)) {
        nextDueDate =
            DateTime(nextDueDate.year, nextDueDate.month + 1, nextDueDate.day);
      }
    } else if (rentType == "نصف سنوي") {
      while (nextDueDate.isBefore(now)) {
        nextDueDate =
            DateTime(nextDueDate.year, nextDueDate.month + 6, nextDueDate.day);
      }
    } else {
      while (nextDueDate.isBefore(now)) {
        nextDueDate =
            DateTime(nextDueDate.year + 1, nextDueDate.month, nextDueDate.day);
      }
    }
    return nextDueDate;
  }

  int _getDaysRemaining(DateTime dueDate) {
    final now = DateTime.now();
    return dueDate.difference(now).inDays;
  }

  Future<void> _checkAndSendAlerts(
    List<Map<String, dynamic>> contracts, {
    bool isRecurring = false,
  }) async {
    List<Map<String, dynamic>> toNotify = [];

    for (var contract in contracts) {
      final dueDate = contract['dueDate'] as DateTime;
      final daysRemaining = _getDaysRemaining(dueDate);
      final isPaid = contract['isPaid'] ?? false;

      final notificationKey =
          '${contract['contractId']}_${contract['dueDate']}';

      bool shouldSend;

      if (isRecurring) {
        shouldSend = (daysRemaining <= 10 || daysRemaining < 0) && !isPaid;
      } else {
        shouldSend = (daysRemaining <= 10 || daysRemaining < 0) &&
            !_sentNotifications.contains(notificationKey) &&
            !isPaid;
      }

      if (shouldSend) {
        contract['daysRemaining'] = daysRemaining;
        toNotify.add(contract);
        if (!isRecurring) {
          _sentNotifications.add(notificationKey);
        }
      }
    }

    if (toNotify.isNotEmpty) {
      await _notificationService.sendDueDateNotifications(toNotify);
      if (mounted && !isRecurring) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('🛎️ تم إرسال ${toNotify.length} تنبيه صوتي'),
            backgroundColor: Colors.deepOrange,
            duration: const Duration(seconds: 2),
          ),
        );
      }
    }
  }

  // ✅ جلب كل البيانات مع الحقول الجديدة (phone, contractNumber, ownerName)
  Stream<List<Map<String, dynamic>>> _getAllContractsWithDueDates() {
    if (_userId.isEmpty) return Stream.value([]);

    return FirebaseFirestore.instance
        .collection('contracts')
        .where('userId', isEqualTo: _userId)
        .snapshots()
        .asyncMap((snapshot) async {
      if (snapshot.docs.isEmpty) return [];

      List<Map<String, dynamic>> allContracts = [];

      // جمع apartment IDs
      final apartmentIds = snapshot.docs
          .map((d) => d.data()['apartmentId']?.toString() ?? '')
          .where((id) => id.isNotEmpty)
          .toSet()
          .toList();

      Map<String, Map<String, dynamic>> apartmentsMap = {};
      Map<String, Map<String, dynamic>> propertiesMap = {};

      if (apartmentIds.isNotEmpty) {
        for (int i = 0; i < apartmentIds.length; i += 30) {
          final chunk = apartmentIds.sublist(
              i, i + 30 > apartmentIds.length ? apartmentIds.length : i + 30);
          final aptSnapshot = await FirebaseFirestore.instance
              .collection('apartments')
              .where(FieldPath.documentId, whereIn: chunk)
              .get();

          for (var doc in aptSnapshot.docs) {
            apartmentsMap[doc.id] = doc.data();
          }
        }

        final propertyIds = apartmentsMap.values
            .map((apt) => apt['propertyId']?.toString() ?? '')
            .where((id) => id.isNotEmpty)
            .toSet()
            .toList();

        if (propertyIds.isNotEmpty) {
          for (int i = 0; i < propertyIds.length; i += 30) {
            final chunk = propertyIds.sublist(
                i, i + 30 > propertyIds.length ? propertyIds.length : i + 30);
            final propSnapshot = await FirebaseFirestore.instance
                .collection('properties')
                .where(FieldPath.documentId, whereIn: chunk)
                .get();

            for (var doc in propSnapshot.docs) {
              propertiesMap[doc.id] = doc.data();
            }
          }
        }
      }

      for (var doc in snapshot.docs) {
        final data = doc.data();
        final contractId = doc.id;
        final apartmentId = data['apartmentId']?.toString() ?? '';
        final contractDateStr = data['contractDate'];
        final rentType = data['rentType'] ?? 'سنوي';
        final installments = data['installments'] as List? ?? [];
        final calendarType = data['calendarType'] ?? 'gregorian';

        String apartmentNumber = '';
        String propertyName = '';
        String ownerName = ''; // ✅ الحقل الجديد

        if (apartmentId.isNotEmpty && apartmentsMap.containsKey(apartmentId)) {
          final aptData = apartmentsMap[apartmentId]!;
          apartmentNumber = aptData['apartmentNumber']?.toString() ?? '';
          final propertyId = aptData['propertyId']?.toString() ?? '';

          if (propertyId.isNotEmpty && propertiesMap.containsKey(propertyId)) {
            final propData = propertiesMap[propertyId]!;
            propertyName = propData['name']?.toString() ??
                propData['title']?.toString() ??
                propData['city']?.toString() ??
                '';
            // ✅ جلب اسم المالك من وثيقة العقار (يمكن أن يكون ownerName أو owner)
            ownerName = propData['ownerName']?.toString() ??
                propData['owner']?.toString() ??
                '';
          }
        }

        // ✅ الحصول على رقم الهاتف من العقد مباشرة
        String phone =
            data['phone']?.toString() ?? data['tenantPhone']?.toString() ?? '';

        // ✅ رقم العقد (يمكن استخدام contractId أو حقل مخصص)
        String contractNumber =
            data['contractNumber']?.toString() ?? contractId;

        List<Map<String, dynamic>> dueDates = [];

        // معالجة الأقساط
        if (installments.isNotEmpty) {
          for (var i = 0; i < installments.length; i++) {
            final inst = installments[i];
            final dueDateValue = inst['dueDate'];
            if (dueDateValue != null && dueDateValue.toString().isNotEmpty) {
              try {
                DateTime dueDate =
                    _convertToGregorian(dueDateValue, calendarType);
                final daysRemaining = _getDaysRemaining(dueDate);
                if (daysRemaining <= 10 || daysRemaining < 0) {
                  dueDates.add({
                    'dueDate': dueDate,
                    'amount': inst['amount']?.toString() ??
                        data['rentAmount']?.toString() ??
                        '0',
                    'isPaid': inst['isPaid'] ?? false,
                    'type': 'قسط رقم ${i + 1}',
                  });
                }
              } catch (e) {
                debugPrint('خطأ في معالجة قسط: $e');
              }
            }
          }
        }

        // معالجة تاريخ الاستحقاق الرئيسي
        final dueDateValue = data['dueDate'];
        if (dueDateValue != null && dueDateValue.toString().isNotEmpty) {
          try {
            DateTime dueDate = _convertToGregorian(dueDateValue, calendarType);
            final daysRemaining = _getDaysRemaining(dueDate);
            final bool isPaid = dueDates.every((d) => d['isPaid'] == true);

            if ((daysRemaining <= 10 || daysRemaining < 0) && !isPaid) {
              dueDates.add({
                'dueDate': dueDate,
                'amount': data['rentAmount']?.toString() ?? '0',
                'isPaid': isPaid,
                'type': 'الاستحقاق الرئيسي',
              });
            }
          } catch (e) {
            debugPrint('خطأ في معالجة الاستحقاق الرئيسي: $e');
          }
        }

        // حساب الدفعة القادمة من تاريخ العقد
        if (contractDateStr != null && contractDateStr.toString().isNotEmpty) {
          try {
            DateTime contractDate =
                _convertToGregorian(contractDateStr, calendarType);
            DateTime nextDueDate =
                _calculateNextDueDate(contractDate, rentType);
            final daysRemaining = _getDaysRemaining(nextDueDate);
            final bool isPaid = dueDates.every((d) => d['isPaid'] == true);

            if ((daysRemaining <= 20 || daysRemaining < 0) && !isPaid) {
              dueDates.add({
                'dueDate': nextDueDate,
                'amount': data['rentAmount']?.toString() ?? '0',
                'isPaid': isPaid,
                'type': 'الدفعة القادمة ($rentType)',
              });
            }
          } catch (e) {
            debugPrint('خطأ في حساب الدفعة القادمة: $e');
          }
        }

        // حذف جميع الدفعات المسددة
        dueDates.removeWhere((d) => d['isPaid'] == true);

// إزالة التكرار
        final Set<String> uniqueDatesSet = {};
        final List<Map<String, dynamic>> uniqueDueDates = [];

        for (var d in dueDates) {
          if (d['dueDate'] != null) {
            final dateKey =
                (d['dueDate'] as DateTime).toIso8601String().substring(0, 10);

            if (!uniqueDatesSet.contains(dateKey)) {
              uniqueDatesSet.add(dateKey);
              uniqueDueDates.add(d);
            }
          }
        }
        uniqueDueDates
            .sort((a, b) => (a['dueDate'] as DateTime).compareTo(b['dueDate']));

        for (var due in uniqueDueDates) {
          allContracts.add({
            'contractId': contractId,
            'contractNumber': contractNumber, // ✅
            'apartmentId': apartmentId,
            'apartmentNumber': apartmentNumber,
            'propertyName': propertyName,
            'tenantName': data['tenantName']?.toString() ?? '',
            'phone': phone, // ✅
            'ownerName': ownerName, // ✅
            'rentAmount': data['rentAmount']?.toString() ?? '0',
            'rentType': rentType,
            'dueDate': due['dueDate'],
            'dueDateStr': _formatDate(due['dueDate'] as DateTime),
            'amount': due['amount'],
            'isPaid': due['isPaid'],
            'type': due['type'],
            'calendarType': calendarType,
            'notes': data['notes']?.toString() ?? '',
          });
        }
      }

      allContracts
          .sort((a, b) => (a['dueDate'] as DateTime).compareTo(b['dueDate']));
      return allContracts;
    });
  }

  String _formatDate(DateTime date) {
    return "${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}";
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("الإشعارات"),
        centerTitle: true,
        elevation: 0,
        backgroundColor: Colors.deepOrange.shade700,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: () {
              setState(() {
                _sentNotifications.clear();
                _initialAlertSent = false;
              });
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text("تم تحديث الإشعارات")),
              );
            },
          ),
          IconButton(
            icon: const Icon(Icons.volume_up),
            onPressed: () async {
              await _notificationService.showNotificationWithSound(
                id: 9999,
                title: '🔊 اختبار الصوت',
                body: 'هذا اختبار للتنبيه الصوتي',
              );
              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('🔊 تم تشغيل اختبار الصوت')),
                );
              }
            },
          ),
        ],
      ),
      body: StreamBuilder<List<Map<String, dynamic>>>(
        stream: _getAllContractsWithDueDates(),
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.error_outline, size: 64, color: Colors.red),
                  const SizedBox(height: 16),
                  Text("خطأ: ${snapshot.error}"),
                  ElevatedButton(
                    onPressed: () => setState(() {}),
                    child: const Text("إعادة المحاولة"),
                  ),
                ],
              ),
            );
          }

          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          final notifications = snapshot.data ?? [];

          _currentNotifications = notifications;

          if (!_initialAlertSent && notifications.isNotEmpty) {
            _initialAlertSent = true;
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (mounted) {
                _checkAndSendAlerts(notifications, isRecurring: false);
              }
            });
          }

          if (notifications.isEmpty) {
            return const Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.notifications_none, size: 64, color: Colors.grey),
                  SizedBox(height: 16),
                  Text(
                    "لا توجد إشعارات حالياً",
                    style: TextStyle(fontSize: 18, color: Colors.grey),
                  ),
                  SizedBox(height: 8),
                  Text(
                    "سيتم عرض الإشعارات عند اقتراب مواعيد الإيجار (10 أيام أو أقل)",
                    style: TextStyle(fontSize: 14, color: Colors.grey),
                  ),
                ],
              ),
            );
          }

          return RefreshIndicator(
            onRefresh: () async {
              setState(() {
                _sentNotifications.clear();
                _initialAlertSent = false;
              });
            },
            child: ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: notifications.length,
              itemBuilder: (context, index) {
                final notification = notifications[index];
                final dueDate = notification['dueDate'] as DateTime;
                final daysRemaining = _getDaysRemaining(dueDate);

                final isOverdue = daysRemaining < 0;
                final isToday = daysRemaining == 0;
                final isSoon = daysRemaining <= 10 && daysRemaining > 0;

                Color cardColor;
                Color iconColor;
                IconData iconData;
                String statusText;
                String warningMessage;

                if (isOverdue) {
                  cardColor = Colors.red.shade50;
                  iconColor = Colors.red.shade700;
                  iconData = Icons.warning_amber_rounded;
                  statusText = "متأخر ${-daysRemaining} أيام";
                  warningMessage =
                      "⚠️ تم تجاوز موعد السداد بـ ${-daysRemaining} أيام، يرجى متابعة المستأجر فوراً!";
                } else if (isToday) {
                  cardColor = Colors.orange.shade50;
                  iconColor = Colors.orange.shade700;
                  iconData = Icons.today;
                  statusText = "اليوم";
                  warningMessage = "📅 موعد السداد اليوم، يرجى متابعة المستأجر";
                } else if (isSoon) {
                  cardColor = Colors.orange.shade50;
                  iconColor = Colors.orange.shade700;
                  iconData = Icons.schedule;
                  statusText = "متبقي $daysRemaining أيام";
                  warningMessage =
                      "⏰ يتبقى $daysRemaining أيام على موعد السداد";
                } else {
                  cardColor = Colors.green.shade50;
                  iconColor = Colors.green.shade700;
                  iconData = Icons.event_available;
                  statusText = "متبقي $daysRemaining أيام";
                  warningMessage = "📆 باقي $daysRemaining يوم على موعد السداد";
                }

                // ✅ الكارد الجديد حسب الطلب مع جميع الحقول
                return FadeSlideIn(
                  id: index,
                  index: index,
                  child: Card(
                    margin: const EdgeInsets.only(bottom: 14),
                    elevation: isOverdue ? 8 : 4,
                    color: cardColor,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(24),
                      side: isOverdue
                          ? BorderSide(color: Colors.red.shade300, width: 1.5)
                          : BorderSide.none,
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(18),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // الهيدر
                          Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: iconColor.withOpacity(0.15),
                                  borderRadius: BorderRadius.circular(18),
                                ),
                                child: Icon(iconData, color: iconColor, size: 30),
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      notification['propertyName']?.isNotEmpty ==
                                              true
                                          ? notification['propertyName']
                                          : 'عقار غير معروف',
                                      style: TextStyle(
                                        fontSize: 18,
                                        fontWeight: FontWeight.bold,
                                        color: Colors.blue.shade800,
                                      ),
                                    ),
                                    const SizedBox(height: 6),
                                    Text(
                                      notification['tenantName'] ?? '',
                                      style: const TextStyle(
                                        fontSize: 17,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      "🚪 شقة ${notification['apartmentNumber']}",
                                      style: TextStyle(
                                        color: Colors.grey.shade700,
                                        fontSize: 14,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 8,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(20),
                                  border: Border.all(color: iconColor),
                                ),
                                child: Text(
                                  statusText,
                                  style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    color: iconColor,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 18),
                          const Divider(),
                          const SizedBox(height: 14),
                          // الصف الأول: المبلغ والتاريخ
                          Row(
                            children: [
                              Expanded(
                                child: _buildInfoChip(
                                  Icons.money,
                                  "${notification['amount']} ر.س",
                                  Colors.blue,
                                ),
                              ),
                              Expanded(
                                child: _buildInfoChip(
                                  Icons.calendar_today,
                                  notification['dueDateStr'] ?? '',
                                  Colors.purple,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          // الصف الثاني: رقم الجوال ورقم العقد
                          Row(
                            children: [
                              Expanded(
                                child: _buildInfoChip(
                                  Icons.phone,
                                  notification['phone'] ?? '',
                                  Colors.green,
                                ),
                              ),
                              Expanded(
                                child: _buildInfoChip(
                                  Icons.description,
                                  "عقد ${notification['contractNumber']}",
                                  Colors.orange,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          // الصف الثالث: اسم المالك ونوع الإيجار
                          Row(
                            children: [
                              Expanded(
                                child: _buildInfoChip(
                                  Icons.person,
                                  notification['ownerName'] ?? '',
                                  Colors.teal,
                                ),
                              ),
                              Expanded(
                                child: _buildInfoChip(
                                  Icons.home_work,
                                  notification['rentType'] ?? '',
                                  Colors.red,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 16),
                          // رسالة الحالة
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: isOverdue
                                  ? Colors.red.shade100
                                  : (isSoon || isToday)
                                      ? Colors.orange.shade100
                                      : Colors.green.shade100,
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  isOverdue
                                      ? Icons.warning
                                      : (isSoon || isToday)
                                          ? Icons.access_time
                                          : Icons.info,
                                  color: isOverdue
                                      ? Colors.red.shade700
                                      : (isSoon || isToday)
                                          ? Colors.orange.shade700
                                          : Colors.green.shade700,
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    warningMessage,
                                    style: TextStyle(
                                      fontWeight: FontWeight.w600,
                                      color: isOverdue
                                          ? Colors.red.shade700
                                          : (isSoon || isToday)
                                              ? Colors.orange.shade700
                                              : Colors.green.shade700,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (notification['isPaid'] == true)
                            Padding(
                              padding: const EdgeInsets.only(top: 12),
                              child: Row(
                                children: [
                                  Icon(
                                    Icons.check_circle,
                                    color: Colors.green.shade700,
                                    size: 18,
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    "تم دفع هذا القسط",
                                    style: TextStyle(
                                      color: Colors.green.shade700,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          );
        },
      ),
    );
  }

  Widget _buildInfoChip(IconData icon, String label, Color color) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 4),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withOpacity(0.3)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: color),
          const SizedBox(width: 4),
          Expanded(
            child: Text(
              label,
              style: TextStyle(fontSize: 12, color: color),
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }
}
