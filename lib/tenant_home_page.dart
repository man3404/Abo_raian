import 'package:flutter/material.dart';
import 'payments_page.dart';

class TenantHomePage extends StatelessWidget {
  final Map<String, dynamic> tenantData;

  const TenantHomePage({
    super.key,
    required this.tenantData,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xffF5F7FA),
      appBar: AppBar(
        elevation: 0,
        centerTitle: true,
        title: const Text(
          "بيانات المستأجر",
          style: TextStyle(
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(18),
        child: Column(
          children: [
            // ================== الكرت العلوي ==================

            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(25),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(25),
                gradient: const LinearGradient(
                  colors: [
                    Color(0xff134E5E),
                    Color(0xff71B280),
                  ],
                ),
              ),
              child: Column(
                children: [
                  Container(
                    width: 90,
                    height: 90,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(50),
                    ),
                    child: const Icon(
                      Icons.person,
                      size: 55,
                      color: Color(0xff134E5E),
                    ),
                  ),
                  const SizedBox(height: 15),
                  Text(
                    tenantData['name']?.toString() ?? '',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 24,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    tenantData['phone']?.toString() ?? '',
                    style: const TextStyle(
                      color: Colors.white70,
                      fontSize: 17,
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 25),

            // ================== البيانات ==================

            buildItem(
              Icons.person_outline,
              "اسم المالك",
              tenantData['ownerName'],
            ),

            buildItem(
              Icons.phone,
              "جوال المالك",
              tenantData['ownerPhone'],
            ),

            buildItem(
              Icons.location_city,
              "المدينة",
              tenantData['city'],
            ),

            buildItem(
              Icons.map,
              "الحي",
              tenantData['district'],
            ),

            buildItem(
              Icons.home_work,
              "العقار",
              tenantData['propertyName'],
            ),

            buildItem(
              Icons.apartment,
              "رقم الشقة",
              tenantData['apartmentNumber'],
            ),

            buildItem(
              Icons.layers,
              "الدور",
              tenantData['floor'],
            ),

            buildItem(
              Icons.attach_money,
              "الإيجار",
              tenantData['rentAmount'],
            ),

            buildItem(
              Icons.payments,
              "نوع الإيجار",
              tenantData['rentType'],
            ),

            buildItem(
              Icons.timelapse,
              "مدة العقد",
              tenantData['contractDuration'],
            ),

            buildItem(
              Icons.confirmation_number,
              "رقم العقد",
              tenantData['contractNumber'],
            ),

            buildItem(
              Icons.date_range,
              "تاريخ العقد",
              tenantData['contractDate'],
            ),

            buildItem(
              Icons.event,
              "تاريخ الانتهاء",
              tenantData['endDate'].toString().trim().isEmpty
                  ? 'غير متوفر'
                  : tenantData['endDate'],
            ),

            buildItem(
              Icons.calendar_month,
              "نوع التقويم",
              tenantData['calendarType'] == 'hijri' ? 'هجري' : 'ميلادي',
            ),

            buildItem(
              Icons.info_outline,
              "حالة العقد",
              tenantData['contractStatus'].toString().trim().isEmpty
                  ? 'غير متوفر'
                  : tenantData['contractStatus'],
            ),

            buildItem(
              Icons.notes,
              "ملاحظات",
              tenantData['notes'].toString().trim().isEmpty
                  ? 'لا توجد ملاحظات'
                  : tenantData['notes'],
            ),

            const SizedBox(height: 25),

            // ================== الأزرار ==================

            Row(
              children: [
                Expanded(
                  child: buildButton(
                    icon: Icons.description,
                    title: "العقد",
                    color: Colors.blue,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: buildButton(
                    icon: Icons.payments,
                    title: "الدفعات",
                    color: Colors.green,
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => PaymentsPage(
                            tenantData: tenantData,
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  // ================== عنصر البيانات ==================

  Widget buildItem(
    IconData icon,
    String title,
    dynamic value,
  ) {
    final text = value == null || value.toString().trim().isEmpty
        ? 'غير متوفر'
        : value.toString();

    return Container(
      margin: const EdgeInsets.only(
        bottom: 15,
      ),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: const [
          BoxShadow(
            color: Colors.black12,
            blurRadius: 8,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 50,
            height: 50,
            decoration: BoxDecoration(
              color: Colors.blue.withOpacity(0.1),
              borderRadius: BorderRadius.circular(15),
            ),
            child: Icon(
              icon,
              color: Colors.blue,
            ),
          ),
          const SizedBox(width: 15),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 15,
                    color: Colors.grey,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  text,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ================== زر ==================

  Widget buildButton({
    required IconData icon,
    required String title,
    required Color color,
    VoidCallback? onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: 120,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(22),
          boxShadow: const [
            BoxShadow(
              color: Colors.black12,
              blurRadius: 8,
              offset: Offset(0, 4),
            ),
          ],
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            CircleAvatar(
              radius: 28,
              backgroundColor: color.withOpacity(0.15),
              child: Icon(
                icon,
                color: color,
                size: 30,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              title,
              style: const TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
