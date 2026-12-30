import 'package:flutter/material.dart';
import 'home_page.dart';
import 'tenants_list_page.dart';
import 'add_property_page.dart';
import 'due_payments_page.dart';
import 'owners_page.dart';
import 'widgets/app_motion.dart';

// ─────────────────────────────────────────────
//  شريط تنقل سفلي ثابت — مشترك بين الرئيسية،
//  المستأجرين، الدفعات، والملاك، حتى يبقى
//  ظاهر ولا يختفي عند فتح صفحة جديدة.
//
//  للاستخدام في صفحة أخرى:
//    bottomNavigationBar: const AppBottomNavBar(currentIndex: 1),
//  (1 = المستأجرين، 3 = الدفعات، 4 = الملاك)
// ─────────────────────────────────────────────
const Color _navBarBg = Color(0xFF1A2744);
const Color _navBarGold = Color(0xFFCB9F2B);

class AppBottomNavBar extends StatelessWidget {
  final int currentIndex;
  const AppBottomNavBar({super.key, required this.currentIndex});

  void _go(BuildContext context, int index) {
    if (index == currentIndex) return;

    Widget page;
    switch (index) {
      case 0:
        page = const HomePage();
        break;
      case 1:
        page = const TenantsListPage();
        break;
      case 2:
        page = const AddPropertyPage();
        break;
      case 3:
        page = const DuePaymentsPage();
        break;
      case 4:
        page = const OwnersPage();
        break;
      default:
        return;
    }

    Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => page));
  }

  @override
  Widget build(BuildContext context) {
    final bottomNavIconSize = MediaQuery.of(context).size.width < 600
        ? 22.0
        : MediaQuery.of(context).size.width < 900
            ? 26.0
            : 30.0;

    return Container(
      decoration: BoxDecoration(
        color: _navBarBg,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.18),
            blurRadius: 20,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: ClipRRect(
        child: BottomNavigationBar(
          backgroundColor: _navBarBg,
          type: BottomNavigationBarType.fixed,
          selectedItemColor: _navBarGold,
          unselectedItemColor: Colors.white54,
          currentIndex: currentIndex,
          showUnselectedLabels: true,
          selectedLabelStyle: const TextStyle(
              fontWeight: FontWeight.bold, fontSize: 12, color: _navBarGold),
          unselectedLabelStyle:
              const TextStyle(fontSize: 11, color: Colors.white70),
          onTap: (index) => _go(context, index),
          items: [
            BottomNavigationBarItem(
              icon: Icon(Icons.home_rounded, size: bottomNavIconSize),
              activeIcon: PopIn(
                child: Icon(Icons.home_rounded, size: bottomNavIconSize),
              ),
              label: "الرئيسية",
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.people_alt_rounded, size: bottomNavIconSize),
              activeIcon: PopIn(
                child: Icon(Icons.people_alt_rounded, size: bottomNavIconSize),
              ),
              label: "المستأجرين",
            ),
            BottomNavigationBarItem(
              icon: Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: _navBarGold,
                  boxShadow: [
                    BoxShadow(
                      color: _navBarGold.withOpacity(0.45),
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
              icon: Icon(Icons.payments_rounded, size: bottomNavIconSize),
              activeIcon: PopIn(
                child: Icon(Icons.payments_rounded, size: bottomNavIconSize),
              ),
              label: "الدفعات",
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.add_business_rounded, size: bottomNavIconSize),
              activeIcon: PopIn(
                child: Icon(Icons.add_business_rounded, size: bottomNavIconSize),
              ),
              label: "الملاك",
            ),
          ],
        ),
      ),
    );
  }
}
