import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:hijri/hijri_calendar.dart';
import 'widgets/app_motion.dart';

class PaymentsPage extends StatelessWidget {
  final Map<String, dynamic> tenantData;

  const PaymentsPage({
    super.key,
    required this.tenantData,
  });

  @override
  Widget build(BuildContext context) {
    List installments = tenantData['installments'] ?? [];

    return Scaffold(
      backgroundColor: const Color(0xffF5F7FA),

      // ================== APP BAR ==================

      appBar: AppBar(
        centerTitle: true,
        title: const Text(
          "الدفعات",
          style: TextStyle(
            fontWeight: FontWeight.bold,
          ),
        ),
      ),

      // ================== BODY ==================

      body: installments.isEmpty
          ? const Center(
              child: Text(
                "لا توجد دفعات",
                style: TextStyle(
                  fontSize: 18,
                ),
              ),
            )
          : ListView.builder(
              padding: const EdgeInsets.all(15),
              itemCount: installments.length,
              itemBuilder: (context, index) {
                final installment = installments[index];

                final dueDate = installment['dueDate'].toString();

                final amount = installment['amount'];

                final isPaid = installment['isPaid'] ?? false;

                int remainingDays = 0;

                try {
                  // ================== إذا التاريخ هجري ==================

                  if (dueDate.contains('/')) {
                    final parts = dueDate.split('/');

                    if (parts.length == 3) {
                      int day = int.parse(parts[0]);

                      int month = int.parse(parts[1]);

                      int year = int.parse(parts[2]);

                      final hijri = HijriCalendar()
                        ..hDay = day
                        ..hMonth = month
                        ..hYear = year;

                      final gregorian = hijri.hijriToGregorian(
                        year,
                        month,
                        day,
                      );

                      final date = DateTime(
                        gregorian.year,
                        gregorian.month,
                        gregorian.day,
                      );

                      final now = DateTime.now();

                      final currentDate = DateTime(
                        now.year,
                        now.month,
                        now.day,
                      );

                      final targetDate = DateTime(
                        date.year,
                        date.month,
                        date.day,
                      );

                      remainingDays = targetDate
                          .difference(
                            currentDate,
                          )
                          .inDays;
                    }
                  }

                  // ================== إذا التاريخ ميلادي ==================

                  else {
                    final date = DateFormat(
                      'yyyy-MM-dd',
                    ).parse(dueDate);

                    final now = DateTime.now();

                    final currentDate = DateTime(
                      now.year,
                      now.month,
                      now.day,
                    );

                    final targetDate = DateTime(
                      date.year,
                      date.month,
                      date.day,
                    );

                    remainingDays = targetDate
                        .difference(
                          currentDate,
                        )
                        .inDays;
                  }
                } catch (e) {}

                // ================== لون الكرت ==================

                Color cardColor = Colors.white;

                if (isPaid) {
                  cardColor = Colors.green.shade100;
                } else {
                  if (remainingDays < 0) {
                    cardColor = Colors.red.shade100;
                  } else if (remainingDays <= 5) {
                    cardColor = Colors.orange.shade100;
                  } else {
                    cardColor = Colors.white;
                  }
                }

                // ================== لون الحالة ==================

                Color statusColor = Colors.blue;

                if (isPaid) {
                  statusColor = Colors.green;
                } else if (remainingDays < 0) {
                  statusColor = Colors.red;
                } else if (remainingDays <= 5) {
                  statusColor = Colors.orange;
                }

                // ================== نص الحالة ==================

                String statusText = '';

                if (isPaid) {
                  statusText = "تم السداد";
                } else {
                  if (remainingDays < 0) {
                    statusText = "${remainingDays.abs()} يوم تأخير";
                  } else {
                    statusText = "$remainingDays يوم متبقي";
                  }
                }

                return FadeSlideIn(
                  id: index,
                  index: index,
                  child: Container(
                    margin: const EdgeInsets.only(
                      bottom: 15,
                    ),
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      color: cardColor,
                      borderRadius: BorderRadius.circular(20),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black12,
                          blurRadius: 6,
                        ),
                      ],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // ================== HEADER ==================
  
                        Row(
                          children: [
                            CircleAvatar(
                              backgroundColor: statusColor,
                              child: Icon(
                                isPaid ? Icons.check : Icons.schedule,
                                color: Colors.white,
                              ),
                            ),
                            const SizedBox(
                              width: 15,
                            ),
                            Expanded(
                              child: Text(
                                "القسط ${index + 1}",
                                style: const TextStyle(
                                  fontSize: 20,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                            Text(
                              isPaid
                                  ? "مدفوع"
                                  : remainingDays < 0
                                      ? "متأخر"
                                      : remainingDays <= 5
                                          ? "قريب"
                                          : "نشط",
                              style: TextStyle(
                                color: statusColor,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
  
                        const SizedBox(
                          height: 20,
                        ),
  
                        // ================== البيانات ==================
  
                        buildRow(
                          Icons.calendar_month,
                          "تاريخ الاستحقاق",
                          dueDate,
                        ),
  
                        buildRow(
                          Icons.attach_money,
                          "المبلغ",
                          amount.toString(),
                        ),
  
                        buildRow(
                          Icons.timer,
                          "الحالة",
                          statusText,
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
    );
  }

  // ================== عنصر ==================

  Widget buildRow(
    IconData icon,
    String title,
    String value,
  ) {
    return Padding(
      padding: const EdgeInsets.only(
        bottom: 12,
      ),
      child: Row(
        children: [
          Icon(
            icon,
            color: Colors.blue,
          ),
          const SizedBox(width: 10),
          Text(
            "$title : ",
            style: const TextStyle(
              fontWeight: FontWeight.bold,
            ),
          ),
          Expanded(
            child: Text(value),
          ),
        ],
      ),
    );
  }
}
