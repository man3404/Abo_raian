import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'tenant_home_page.dart';

class TenantLoginPage extends StatefulWidget {
  const TenantLoginPage({super.key});

  @override
  State<TenantLoginPage> createState() => _TenantLoginPageState();
}

class _TenantLoginPageState extends State<TenantLoginPage> {
  final searchController = TextEditingController();

  bool loading = false;

  @override
  void dispose() {
    searchController.dispose();
    super.dispose();
  }

  Future<void> loginTenant() async {
    setState(() {
      loading = true;
    });

    String value = searchController.text.trim();

    String normalize(String phone) {
      phone = phone.replaceAll(' ', '');

      if (phone.startsWith('+966')) {
        return '0${phone.substring(4)}';
      }

      if (phone.startsWith('966')) {
        return '0${phone.substring(3)}';
      }

      return phone;
    }

    value = normalize(value);

    // ✅ منع البحث بقيمة فارغة أو قصيرة (كانت تطابق أي عقد بدون جوال)
    if (value.length < 3) {
      setState(() => loading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('أدخل رقم الجوال أو رقم العقد بشكل صحيح')),
      );
      return;
    }

    // ✅ استعلام موجّه بدل تحميل جميع العقود لكل المستخدمين
    // الجوال محفوظ بصيغة +9665xxxxxxxx لذلك نبحث بكل الصيغ المحتملة
    final phoneVariants = <String>{value};
    if (value.startsWith('05')) {
      phoneVariants.add('+966${value.substring(1)}');
      phoneVariants.add('966${value.substring(1)}');
    }

    List<QueryDocumentSnapshot> matchedDocs = [];

    try {
      final contracts = FirebaseFirestore.instance.collection('contracts');

      final byPhone = await contracts
          .where('phone', whereIn: phoneVariants.toList())
          .limit(1)
          .get();

      matchedDocs = byPhone.docs;

      if (matchedDocs.isEmpty) {
        final byContract = await contracts
            .where('contractNumber', isEqualTo: value)
            .limit(1)
            .get();

        matchedDocs = byContract.docs;
      }
    } catch (e) {
      debugPrint('Tenant login error: $e');
    }

    if (!mounted) return;

    setState(() {
      loading = false;
    });

    if (matchedDocs.isNotEmpty) {
      final data =
          matchedDocs.first.data() as Map<String, dynamic>;

      final tenantData = {
        // ================== بيانات المستأجر ==================

        'name': data['tenantName'] ?? '',

        'phone': data['phone'] ?? '',

        // ================== بيانات المالك ==================

        'ownerName': data['ownerName'] ?? '',

        'ownerPhone': data['ownerPhone'] ?? '',

        // ================== الموقع ==================

        'city': data['city'] ?? '',

        'district': data['district'] ?? '',

        // ================== العقار ==================

        'propertyName': data['propertyName'] ?? '',

        'apartmentNumber': data['apartmentNumber'] ?? '',

        'floor': data['floor'] ?? '',

        // ================== الإيجار ==================

        'rentAmount': data['rentAmount'] ?? '',

        'rentType': data['rentType'] ?? '',

        // ================== العقد ==================

        'contractNumber': data['contractNumber'] ?? '',

        'contractDate': data['contractDate'] ?? '',

        'contractDuration': data['contractDuration'] ?? '',

        // ================== تاريخ الانتهاء تلقائي ==================

        'endDate': (() {
          try {
            final calendarType =
                data['calendarType']?.toString() ??
                    'gregorian';

            final contractDate =
                data['contractDate']?.toString() ?? '';

            final duration =
                data['contractDuration']?.toString() ?? '';

            // ================== هجري ==================

            if (calendarType == 'hijri') {
              if (contractDate.isEmpty) {
                return '';
              }

              final parts = contractDate.split('/');

              if (parts.length != 3) {
                return '';
              }

              int day = int.parse(parts[0]);

              int month = int.parse(parts[1]);

              int year = int.parse(parts[2]);

              int yearsToAdd = 1;

              if (duration.contains('سنتين')) {
                yearsToAdd = 2;
              } else if (duration.contains('ثلاث')) {
                yearsToAdd = 3;
              }

              final endYear = year + yearsToAdd;

              return "$day/${month.toString().padLeft(2, '0')}/$endYear";
            }

            // ================== ميلادي ==================

            if (contractDate.isEmpty) {
              return '';
            }

            final date = DateTime.parse(contractDate);

            int yearsToAdd = 1;

            if (duration.contains('سنتين')) {
              yearsToAdd = 2;
            } else if (duration.contains('ثلاث')) {
              yearsToAdd = 3;
            }

            final endDate = DateTime(
              date.year + yearsToAdd,
              date.month,
              date.day,
            );

            return "${endDate.year}-${endDate.month.toString().padLeft(2, '0')}-${endDate.day.toString().padLeft(2, '0')}";
          } catch (e) {
            return '';
          }
        })(),

        // ================== حالة العقد ==================

        'contractStatus':
            data['status'] == 'active'
                ? 'نشط'
                : 'منتهي',

        // ================== التقويم ==================

        'calendarType':
            data['calendarType'] ?? 'gregorian',

        // ================== الملاحظات ==================

        'notes': data['notes'] ?? '',

        // ================== الأقساط ==================

        'installments':
            data['installments'] ?? [],
      };

      if (!mounted) return;

      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => TenantHomePage(
            tenantData: tenantData,
          ),
        ),
      );
    } else {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            "بيانات الدخول غير صحيحة",
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor:
          const Color.fromARGB(255, 223, 232, 230),
      appBar: AppBar(
        centerTitle: true,
        title: const Text(
          "دخول المستأجر",
        ),
      ),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Container(
            padding: const EdgeInsets.all(25),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius:
                  BorderRadius.circular(25),
              boxShadow: const [
                BoxShadow(
                  color: Colors.black12,
                  blurRadius: 10,
                  offset: Offset(0, 5),
                ),
              ],
            ),
            child: Column(
              children: [
                const Icon(
                  Icons.person,
                  size: 90,
                  color: Colors.blue,
                ),

                const SizedBox(height: 20),

                const Text(
                  "تسجيل دخول المستأجر",
                  style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                  ),
                ),

                const SizedBox(height: 25),

                TextField(
                  controller: searchController,
                  decoration: InputDecoration(
                    labelText:
                        "رقم الجوال أو رقم العقد",
                    prefixIcon: const Icon(
                      Icons.search,
                    ),
                    border: OutlineInputBorder(
                      borderRadius:
                          BorderRadius.circular(15),
                    ),
                  ),
                ),

                const SizedBox(height: 30),

                SizedBox(
                  width: double.infinity,
                  height: 55,
                  child: ElevatedButton(
                    onPressed:
                        loading ? null : loginTenant,
                    style:
                        ElevatedButton.styleFrom(
                      backgroundColor:
                          Colors.blue,
                      shape:
                          RoundedRectangleBorder(
                        borderRadius:
                            BorderRadius.circular(
                          18,
                        ),
                      ),
                    ),
                    child: loading
                        ? const CircularProgressIndicator(
                            color: Colors.white,
                          )
                        : const Text(
                            "دخول",
                            style: TextStyle(
                              fontWeight:
                                  FontWeight.bold,
                              color: Colors.white,
                              fontSize: 18,
                            ),
                          ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}