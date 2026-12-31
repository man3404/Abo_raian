import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'tenant_login_page.dart';
// ignore: unused_import
import 'home_page.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'biometric_page.dart';
import 'signup_page.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'services/device_service.dart';
import 'waiting_approval_page.dart';
import 'forgot_password_page.dart';
import 'package:flutter/foundation.dart';
import 'notification_service.dart';
import 'widgets/app_motion.dart';
import 'widgets/mascan_logo.dart';
import 'dart:math' as math;

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});
  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> with TickerProviderStateMixin {
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _isLoading = false;
  bool _obscurePassword = true;
  late AnimationController _fadeController;
  late AnimationController _slideController;
  late Animation<double> _fadeAnimation;
  late Animation<Offset> _slideAnimation;

  static const Color _goldPrimary = Color(0xFF1A2744);
  static const Color _goldLight = Color(0xFF35496E);
  static const Color _goldShine = Color(0xFF6883AC);
  static const Color _goldDark = Color(0xFF0D1626);
  static const Color _goldBorder = Color(0xFF425977);
  static const Color _marbleWhite = Color(0xFFF2F4F7);
  static const Color _cardBg = Color(0xFFFCFDFE);
  static const Color _fieldBg = Color(0xFFE9EDF2);
  static const Color _textDark = Color(0xFF101A2A);
  static const Color _textSub = Color(0xFF4A5A70);
  static const Color _textHint = Color(0xFF7E8CA0);
  // ── ذهب أصيل للمسات الفاخرة (إطارات، حواف، تفاصيل زخرفية) ──
  static const Color _trueGold = Color(0xFFC9A227);
  static const Color _trueGoldSoft = Color(0xFFE9CE8A);
  static const Color _trueGoldDeep = Color(0xFF8B6914);

  @override
  void initState() {
    super.initState();
    resetUseAnother();
    _fadeController = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 900));
    _slideController = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 700));
    _fadeAnimation =
        CurvedAnimation(parent: _fadeController, curve: Curves.easeInOut);
    _slideAnimation =
        Tween<Offset>(begin: const Offset(0, 0.06), end: Offset.zero).animate(
            CurvedAnimation(
                parent: _slideController, curve: Curves.easeOutCubic));
    _fadeController.forward();
    _slideController.forward();
  }

  // ── زخرفة زوايا ذهبية كلاسيكية (إطار على طراز البراويز الفاخرة) ──
  Widget _buildCornerOrnament(int quarterTurns, {double size = 24}) {
    return Transform.rotate(
      angle: quarterTurns * (math.pi / 2),
      child: CustomPaint(
        size: Size(size, size),
        painter: _CornerBracketPainter(color: _trueGold),
      ),
    );
  }

  Widget _withGoldFrame(Widget child, {double inset = 9}) {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        child,
        Positioned(top: inset, left: inset, child: _buildCornerOrnament(0)),
        Positioned(top: inset, right: inset, child: _buildCornerOrnament(1)),
        Positioned(bottom: inset, right: inset, child: _buildCornerOrnament(2)),
        Positioned(bottom: inset, left: inset, child: _buildCornerOrnament(3)),
      ],
    );
  }

  Future<void> resetUseAnother() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('useAnother', false);
  }

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    _fadeController.dispose();
    _slideController.dispose();
    super.dispose();
  }

  Future<void> signIn() async {
    if (_emailController.text.isEmpty || _passwordController.text.isEmpty) {
      _showSnack("يرجى تعبئة جميع الحقول", _goldDark);
      return;
    }
    setState(() => _isLoading = true);
    try {
      await FirebaseAuth.instance.signInWithEmailAndPassword(
          email: _emailController.text.trim(),
          password: _passwordController.text.trim());
      DeviceService.freshSignIn = true;

      final user = FirebaseAuth.instance.currentUser!;
      final doc = await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .get();
      if (!doc.exists) {
        await FirebaseAuth.instance.signOut();
        _showSnack("بيانات المستخدم غير موجودة", Colors.red);
        return;
      }
      final data = doc.data()!;
      if (data['isBlocked'] == true) {
        await FirebaseAuth.instance.signOut();
        _showSnack("الحساب موقوف", Colors.red);
        return;
      }
      if (data['subscriptionStatus'] != 'active') {
        await FirebaseAuth.instance.signOut();
        _showSnack("الاشتراك موقوف", Colors.red);
        return;
      }
      final end = data['subscriptionEnd'];
      if (end == null) {
        await FirebaseAuth.instance.signOut();
        _showSnack("لا يوجد اشتراك فعال", Colors.red);
        return;
      }
      final endDate = (end as Timestamp).toDate();
      if (DateTime.now().isAfter(endDate)) {
        await FirebaseAuth.instance.signOut();
        _showSnack("انتهى الاشتراك", Colors.red);
        return;
      }
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool('useAnother', false);
      final approved = await DeviceService.checkDeviceApproval();
      if (!approved) {
        if (mounted)
          Navigator.pushAndRemoveUntil(
              context,
              MaterialPageRoute(builder: (_) => const WaitingApprovalPage()),
              (r) => false);
        return;
      }
      // على الجوال يُسجَّل الدخول بعد تجاوز شاشة البصمة
      if (kIsWeb) DeviceService.recordLogin();
      // ✅ بدون await: كان يؤخر الدخول ثانية كاملة لكل عقد مستحق
      NotificationService().sendBackgroundNotifications();
      if (mounted) {
        if (kIsWeb) {
          Navigator.pushReplacement(
              context, MaterialPageRoute(builder: (_) => const HomePage()));
        } else {
          Navigator.pushReplacement(
              context,
              PageRouteBuilder(
                transitionDuration: const Duration(milliseconds: 600),
                pageBuilder: (_, __, ___) => const BiometricPage(),
                transitionsBuilder: (_, animation, __, child) =>
                    FadeTransition(opacity: animation, child: child),
              ));
        }
      }
    } catch (e) {
      _showSnack("خطأ في تسجيل الدخول، تحقق من البيانات", Colors.red.shade700);
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _showSnack(String msg, Color color) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(msg,
          style: const TextStyle(
              color: Colors.white, fontWeight: FontWeight.w700)),
      backgroundColor: color,
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      margin: const EdgeInsets.all(16),
    ));
  }

  // ══════════════════════════════════════════════════════════════
  //  نقاط الكسر (Breakpoints) للتجاوب مع جميع الشاشات
  // ══════════════════════════════════════════════════════════════
  static const double _kSmallPhoneBreakpoint = 360;
  static const double _kTabletBreakpoint = 700;
  static const double _kDesktopBreakpoint = 1000;

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    return MediaQuery(
      // منع تكبير خط النظام (إمكانية الوصول) من كسر التخطيط في الشاشات الصغيرة
      data: mq.copyWith(
        textScaler:
            mq.textScaler.clamp(minScaleFactor: 0.9, maxScaleFactor: 1.15),
      ),
      child: Scaffold(
        backgroundColor: _marbleWhite,
        body: Stack(
          children: [
            Positioned.fill(child: CustomPaint(painter: _WhiteMarblePainter())),
            SafeArea(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final width = constraints.maxWidth;
                  final isDesktop = width >= _kDesktopBreakpoint;
                  final isTablet = width >= _kTabletBreakpoint && !isDesktop;
                  final isSmallPhone = width < _kSmallPhoneBreakpoint;

                  return FadeTransition(
                    opacity: _fadeAnimation,
                    child: isDesktop
                        ? _buildDesktopLayout(constraints)
                        : _buildCompactLayout(constraints,
                            isTablet: isTablet, isSmallPhone: isSmallPhone),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ── تخطيط الشاشات الكبيرة (ويب / حاسوب) — قسمان جنبًا إلى جنب ──
  Widget _buildDesktopLayout(BoxConstraints constraints) {
    // تحديد أقصى عرض للمحتوى لمنع تمدده بشكل مبالغ فيه على الشاشات فائقة الاتساع (Ultra-wide)
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1400),
        child: SizedBox(
          height: constraints.maxHeight,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // اللوحة الجانبية — الهوية والشعار
              Expanded(
                flex: 5,
                child: SingleChildScrollView(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 48, vertical: 40),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 460),
                      child: SlideTransition(
                        position: _slideAnimation,
                        child: _buildBrandPanel(),
                      ),
                    ),
                  ),
                ),
              ),
              // فاصل ذهبي رفيع
              Container(
                width: 1,
                margin: const EdgeInsets.symmetric(vertical: 40),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.transparent,
                      _goldBorder.withOpacity(0.45),
                      Colors.transparent,
                    ],
                  ),
                ),
              ),
              // لوحة نموذج تسجيل الدخول
              Expanded(
                flex: 4,
                child: SingleChildScrollView(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 40, vertical: 32),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 440),
                      child: SlideTransition(
                        position: _slideAnimation,
                        child: Column(
                          children: [
                            FadeSlideIn(
                              delay: const Duration(milliseconds: 180),
                              child: _buildFormCard(),
                            ),
                            const SizedBox(height: 22),
                            _buildSignupPrompt(),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ── تخطيط الهواتف والأجهزة اللوحية — عمود واحد متمركز ──
  Widget _buildCompactLayout(BoxConstraints constraints,
      {required bool isTablet, required bool isSmallPhone}) {
    final horizontalPadding = isTablet ? 48.0 : (isSmallPhone ? 14.0 : 22.0);
    final maxContentWidth = isTablet ? 560.0 : 480.0;

    return Center(
      child: SingleChildScrollView(
        padding:
            EdgeInsets.symmetric(horizontal: horizontalPadding, vertical: 24),
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: maxContentWidth),
          child: SlideTransition(
            position: _slideAnimation,
            child: Column(
              children: [
                SizedBox(height: isSmallPhone ? 8 : 16),
                _buildLogoPanel(isSmallPhone: isSmallPhone),
                SizedBox(height: isSmallPhone ? 20 : 28),
                FadeSlideIn(
                  delay: const Duration(milliseconds: 180),
                  child: _buildFormCard(isSmallPhone: isSmallPhone),
                ),
                SizedBox(height: isSmallPhone ? 18 : 24),
                FadeSlideIn(
                  delay: const Duration(milliseconds: 320),
                  child: _buildSignupPrompt(isSmallPhone: isSmallPhone),
                ),
                const SizedBox(height: 20),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ── شريط "ليس لديك حساب؟" المشترك بين التخطيطين ──
  Widget _buildSignupPrompt({bool isSmallPhone = false}) {
    return Container(
      padding: EdgeInsets.symmetric(
          horizontal: isSmallPhone ? 14 : 20, vertical: isSmallPhone ? 12 : 14),
      decoration: BoxDecoration(
        color: _cardBg.withOpacity(0.7),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: _trueGold.withOpacity(0.4), width: 1.2),
        boxShadow: [
          BoxShadow(
              color: _goldPrimary.withOpacity(0.06),
              blurRadius: 12,
              offset: const Offset(0, 4)),
        ],
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Flexible(
            child: Text("ليس لديك حساب؟ ",
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                    color: _textSub,
                    fontSize: isSmallPhone ? 12.5 : 14,
                    fontWeight: FontWeight.w500)),
          ),
          GestureDetector(
            onTap: () => Navigator.push(
                context, MaterialPageRoute(builder: (_) => const SignUpPage())),
            child: ShaderMask(
              shaderCallback: (bounds) => const LinearGradient(
                colors: [
                  Color.from(alpha: 1, red: 0.055, green: 0.004, blue: 0.282),
                  Color.fromARGB(255, 51, 6, 150),
                  Color.fromARGB(255, 1, 40, 98)
                ],
              ).createShader(bounds),
              child: Text("إنشاء حساب",
                  style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w900,
                      fontSize: isSmallPhone ? 15 : 16.5)),
            ),
          ),
        ],
      ),
    );
  }

  // ── لوحة الهوية الموسّعة للشاشات الكبيرة (شعار + عنوان + مزايا) ──
  Widget _buildBrandPanel() {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        _buildLogoPanel(),
        const SizedBox(height: 36),
        _buildFeatureRow(
            icon: Icons.apartment_rounded, label: "إدارة العقارات والشقق"),
        const SizedBox(height: 14),
        _buildFeatureRow(
            icon: Icons.receipt_long_rounded, label: "متابعة العقود والدفعات"),
        const SizedBox(height: 14),
        _buildFeatureRow(
            icon: Icons.notifications_active_rounded,
            label: "تنبيهات فورية وذكية"),
      ],
    );
  }

  Widget _buildFeatureRow({required IconData icon, required String label}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Container(
          padding: const EdgeInsets.all(9),
          decoration: BoxDecoration(
            color: _goldPrimary.withOpacity(0.12),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: _goldBorder.withOpacity(0.4)),
          ),
          child: Icon(icon, color: _goldPrimary, size: 18),
        ),
        const SizedBox(width: 12),
        Text(label,
            style: TextStyle(
                color: _textSub, fontSize: 14, fontWeight: FontWeight.w600)),
      ],
    );
  }

  Widget _buildLogoPanel({bool isSmallPhone = false}) {
    final double iconBox = isSmallPhone ? 78 : 100;
    final double titleSize = isSmallPhone ? 26 : 34;
    final double titleSpacing = isSmallPhone ? 6 : 10;
    final double subtitleSize = isSmallPhone ? 12.5 : 14;

    return _withGoldFrame(
      Container(
        width: double.infinity,
        padding: EdgeInsets.fromLTRB(
            isSmallPhone ? 16 : 24,
            isSmallPhone ? 26 : 36,
            isSmallPhone ? 16 : 24,
            isSmallPhone ? 22 : 32),
        decoration: BoxDecoration(
          color: _cardBg.withOpacity(0.88),
          borderRadius: BorderRadius.circular(28),
          border: Border.all(color: _trueGold.withOpacity(0.55), width: 2.2),
          boxShadow: [
            BoxShadow(
                color: _goldPrimary.withOpacity(0.28),
                blurRadius: 40,
                spreadRadius: 2,
                offset: const Offset(0, 12)),
            BoxShadow(
                color: _trueGold.withOpacity(0.22),
                blurRadius: 20,
                offset: const Offset(0, 4)),
            BoxShadow(
                color: Colors.white.withOpacity(0.95),
                blurRadius: 10,
                offset: const Offset(-2, -4)),
          ],
        ),
        child: Column(
          children: [
            // ── أيقونة الشعار ──
            Container(
              width: iconBox,
              height: iconBox,
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [_goldLight, _goldPrimary, _goldDark],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  stops: [0.0, 0.55, 1.0],
                ),
                borderRadius: BorderRadius.circular(26),
                border:
                    Border.all(color: _trueGold.withOpacity(0.8), width: 2.0),
                boxShadow: [
                  BoxShadow(
                      color: _goldPrimary.withOpacity(0.65),
                      blurRadius: 30,
                      spreadRadius: 2,
                      offset: const Offset(0, 10)),
                  BoxShadow(
                      color: _trueGold.withOpacity(0.35),
                      blurRadius: 10,
                      offset: const Offset(0, 0)),
                  BoxShadow(
                      color: Colors.white.withOpacity(0.7),
                      blurRadius: 8,
                      offset: const Offset(-3, -3)),
                ],
              ),
              child: Center(
                child: AnimatedMascanLogo(size: iconBox * 0.94, tile: false),
              ),
            ),
            SizedBox(height: isSmallPhone ? 14 : 20),
            // ── اسم التطبيق بتدرج ذهبي حقيقي (لمسة نقش فاخرة) ──
            FittedBox(
              fit: BoxFit.scaleDown,
              child: ShaderMask(
                shaderCallback: (bounds) => const LinearGradient(
                  colors: [
                    _goldDark,
                    _trueGoldDeep,
                    _trueGold,
                    _trueGoldSoft,
                    _trueGold,
                    _trueGoldDeep,
                    _goldDark,
                  ],
                  stops: [0.0, 0.15, 0.35, 0.5, 0.65, 0.85, 1.0],
                ).createShader(bounds),
                child: Text(
                  "MASCAN",
                  style: TextStyle(
                    fontSize: titleSize,
                    fontWeight: FontWeight.w900,
                    color: Colors.white,
                    letterSpacing: titleSpacing,
                  ),
                ),
              ),
            ),
            SizedBox(height: isSmallPhone ? 8 : 10),
            // ── خط زخرفي ذهبي ──
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                    width: 34, height: 1.4, color: _trueGold.withOpacity(0.55)),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  child: Icon(Icons.diamond_outlined,
                      size: 13, color: _trueGold.withOpacity(0.9)),
                ),
                Container(
                    width: 34, height: 1.4, color: _trueGold.withOpacity(0.55)),
              ],
            ),
            SizedBox(height: isSmallPhone ? 8 : 10),
            Text("إدارة العقارات بشكل احترافي وذكي",
                textAlign: TextAlign.center,
                style: TextStyle(
                    color: _textSub,
                    fontSize: subtitleSize,
                    letterSpacing: 0.3,
                    fontWeight: FontWeight.w600)),
          ],
        ),
      ),
    );
  }

  Widget _buildFormCard({bool isSmallPhone = false}) {
    return _withGoldFrame(
      Container(
        padding: EdgeInsets.fromLTRB(
            isSmallPhone ? 16 : 22,
            isSmallPhone ? 22 : 28,
            isSmallPhone ? 16 : 22,
            isSmallPhone ? 20 : 26),
        decoration: BoxDecoration(
          color: _cardBg.withOpacity(0.84),
          borderRadius: BorderRadius.circular(32),
          border: Border.all(color: _trueGold.withOpacity(0.5), width: 2.0),
          boxShadow: [
            BoxShadow(
                color: Colors.black.withOpacity(0.09),
                blurRadius: 40,
                spreadRadius: 1,
                offset: const Offset(0, 16)),
            BoxShadow(
                color: _trueGold.withOpacity(0.18),
                blurRadius: 28,
                offset: const Offset(0, 6)),
            BoxShadow(
                color: Colors.white.withOpacity(0.98),
                blurRadius: 12,
                offset: const Offset(-3, -5)),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Container(
                  padding: const EdgeInsets.all(2),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(26),
                    border: Border.all(
                        color: _trueGold.withOpacity(0.8), width: 1.1),
                  ),
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                          colors: [_goldShine, _goldLight, _goldPrimary],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight),
                      borderRadius: BorderRadius.circular(24),
                      boxShadow: [
                        BoxShadow(
                            color: _goldPrimary.withOpacity(0.45),
                            blurRadius: 14,
                            offset: const Offset(0, 4))
                      ],
                    ),
                    child: const Text("دخول",
                        style: TextStyle(
                            color: Colors.white,
                            fontSize: 12.5,
                            letterSpacing: 0.5,
                            fontWeight: FontWeight.w900)),
                  ),
                ),
                Flexible(
                  child: Text("تسجيل الدخول",
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          color: _textDark,
                          fontSize: isSmallPhone ? 19 : 23,
                          letterSpacing: 0.3,
                          fontWeight: FontWeight.w900)),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerRight,
              child: Text("أدخل بياناتك للمتابعة",
                  style: TextStyle(
                      color: _textSub,
                      fontSize: isSmallPhone ? 12.5 : 13.5,
                      fontWeight: FontWeight.w500)),
            ),
            SizedBox(height: isSmallPhone ? 18 : 22),
            _buildTextField(
                controller: _emailController,
                hint: "البريد الإلكتروني",
                icon: Icons.alternate_email_rounded,
                keyboardType: TextInputType.emailAddress,
                isSmallPhone: isSmallPhone),
            const SizedBox(height: 14),
            _buildTextField(
              controller: _passwordController,
              hint: "كلمة المرور",
              icon: Icons.lock_outline_rounded,
              obscure: _obscurePassword,
              isSmallPhone: isSmallPhone,
              suffixIcon: IconButton(
                icon: Icon(
                    _obscurePassword
                        ? Icons.visibility_outlined
                        : Icons.visibility_off_outlined,
                    color: _textSub,
                    size: 20),
                onPressed: () =>
                    setState(() => _obscurePassword = !_obscurePassword),
              ),
            ),
            const SizedBox(height: 10),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                        builder: (_) => const ForgotPasswordPage())),
                style: TextButton.styleFrom(
                    padding: EdgeInsets.zero,
                    minimumSize: Size.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap),
                child: Text("نسيت كلمة المرور؟",
                    style: TextStyle(
                        color: const Color.fromARGB(255, 34, 1, 132),
                        fontSize: isSmallPhone ? 14.5 : 16.5,
                        fontWeight: FontWeight.bold)),
              ),
            ),
            SizedBox(height: isSmallPhone ? 16 : 20),
            _isLoading
                ? const Center(
                    child: SizedBox(
                        width: 28,
                        height: 28,
                        child: CircularProgressIndicator(
                            color: _goldPrimary, strokeWidth: 2.5)))
                : _buildGoldenButton(
                    label: "تسجيل الدخول",
                    onTap: signIn,
                    isSmallPhone: isSmallPhone),
            SizedBox(height: isSmallPhone ? 14 : 18),
            Row(
              children: [
                Expanded(
                    child: Divider(
                        color: _trueGold.withOpacity(0.35), thickness: 1)),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  child: Text("أو",
                      style: TextStyle(
                          color: _textSub,
                          fontSize: 13,
                          fontWeight: FontWeight.w600)),
                ),
                Expanded(
                    child: Divider(
                        color: _trueGold.withOpacity(0.35), thickness: 1)),
              ],
            ),
            SizedBox(height: isSmallPhone ? 14 : 18),
            _buildOutlinedButton(
              label: "دخول كمستأجر",
              icon: Icons.person_outline_rounded,
              isSmallPhone: isSmallPhone,
              onTap: () => Navigator.push(context,
                  MaterialPageRoute(builder: (_) => TenantLoginPage())),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTextField({
    required TextEditingController controller,
    required String hint,
    required IconData icon,
    bool obscure = false,
    Widget? suffixIcon,
    TextInputType keyboardType = TextInputType.text,
    bool isSmallPhone = false,
  }) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
              color: _goldPrimary.withOpacity(0.08),
              blurRadius: 12,
              offset: const Offset(0, 4)),
          BoxShadow(
              color: Colors.white.withOpacity(0.9),
              blurRadius: 6,
              offset: const Offset(-1, -2)),
        ],
      ),
      child: TextField(
        controller: controller,
        obscureText: obscure,
        keyboardType: keyboardType,
        textAlign: TextAlign.right,
        textDirection: TextDirection.rtl,
        style: TextStyle(
            color: _textDark,
            fontSize: isSmallPhone ? 14.5 : 15.5,
            fontWeight: FontWeight.w600),
        decoration: InputDecoration(
          hintText: hint,
          hintStyle: const TextStyle(
              color: _textHint, fontSize: 14, fontWeight: FontWeight.w400),
          prefixIcon: Container(
            margin: const EdgeInsets.all(10),
            padding: const EdgeInsets.all(7),
            decoration: BoxDecoration(
              color: _goldPrimary.withOpacity(0.12),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: _goldPrimary, size: 19),
          ),
          suffixIcon: suffixIcon,
          filled: true,
          fillColor: _fieldBg,
          contentPadding: EdgeInsets.symmetric(
              horizontal: 18, vertical: isSmallPhone ? 14 : 18),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide:
                BorderSide(color: _goldBorder.withOpacity(0.45), width: 1.3),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: const BorderSide(color: _trueGold, width: 2.2),
          ),
        ),
      ),
    );
  }

  Widget _buildGoldenButton(
      {required String label,
      required VoidCallback onTap,
      bool isSmallPhone = false}) {
    return PressScale(
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(2.2),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: _trueGold.withOpacity(0.85), width: 1.2),
          ),
          child: Sheen(
            borderRadius: BorderRadius.circular(18),
            child: Container(
              width: double.infinity,
              height: isSmallPhone ? 52 : 60,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(18),
                gradient: const LinearGradient(
                  colors: [_goldShine, _goldLight, _goldPrimary, _goldDark],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  stops: [0.0, 0.3, 0.65, 1.0],
                ),
                border: Border.all(color: _goldShine.withOpacity(0.6), width: 1.0),
                boxShadow: [
                  BoxShadow(
                      color: _goldPrimary.withOpacity(0.7),
                      blurRadius: 28,
                      spreadRadius: 1,
                      offset: const Offset(0, 10)),
                  BoxShadow(
                      color: _trueGold.withOpacity(0.35),
                      blurRadius: 14,
                      offset: const Offset(0, 2)),
                  BoxShadow(
                      color: Colors.white.withOpacity(0.6),
                      blurRadius: 6,
                      offset: const Offset(0, -2)),
                ],
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.login_rounded, color: Colors.white, size: 20),
                  const SizedBox(width: 10),
                  Text("تسجيل الدخول",
                      style: TextStyle(
                          fontSize: isSmallPhone ? 16 : 17.5,
                          fontWeight: FontWeight.w900,
                          color: Colors.white,
                          letterSpacing: 0.8)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildOutlinedButton(
      {required String label,
      required IconData icon,
      required VoidCallback onTap,
      bool isSmallPhone = false}) {
    return PressScale(
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          width: double.infinity,
          height: isSmallPhone ? 50 : 56,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: _goldBorder, width: 1.8),
            color: _cardBg.withOpacity(0.6),
            boxShadow: [
              BoxShadow(
                  color: _goldPrimary.withOpacity(0.12),
                  blurRadius: 16,
                  offset: const Offset(0, 5)),
              BoxShadow(
                  color: Colors.white.withOpacity(0.85),
                  blurRadius: 6,
                  offset: const Offset(-1, -2)),
            ],
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.all(5),
                decoration: BoxDecoration(
                  color: _goldPrimary.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(icon, color: _goldPrimary, size: 18),
              ),
              const SizedBox(width: 10),
              Flexible(
                child: Text(label,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        color: _goldPrimary,
                        fontSize: isSmallPhone ? 14.5 : 15.5,
                        letterSpacing: 0.3,
                        fontWeight: FontWeight.w800)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ══════════════════════════════════════════════════════════════
//  رسّام زخرفة الزاوية الذهبية — إطار كلاسيكي على طراز البراويز
// ══════════════════════════════════════════════════════════════
class _CornerBracketPainter extends CustomPainter {
  final Color color;
  const _CornerBracketPainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final linePaint = Paint()
      ..color = color.withOpacity(0.85)
      ..strokeWidth = 1.6
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;

    // زاوية على شكل حرف L (الحافة العلوية + الحافة اليسرى)
    canvas.drawLine(
        const Offset(0, 0), Offset(size.width * 0.62, 0), linePaint);
    canvas.drawLine(
        const Offset(0, 0), Offset(0, size.height * 0.62), linePaint);

    // نقطة زخرفية صغيرة عند رأس الزاوية (شكل ماسي)
    final diamondPaint = Paint()
      ..color = color.withOpacity(0.9)
      ..style = PaintingStyle.fill;
    const double d = 3.2;
    final path = Path()
      ..moveTo(d, 0)
      ..lineTo(d * 2, d)
      ..lineTo(d, d * 2)
      ..lineTo(0, d)
      ..close();
    canvas.drawPath(path, diamondPaint);
  }

  @override
  bool shouldRepaint(covariant _CornerBracketPainter oldDelegate) =>
      oldDelegate.color != color;
}

// ══════════════════════════════════════════════════════════════
//  رسام الخلفية — رخام أبيض بعروق ذهبية فاتحة
// ══════════════════════════════════════════════════════════════
class _WhiteMarblePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final bgPaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          Color(0xFFF3F5F8),
          Color(0xFFF7F9FB),
          Color(0xFFEFF2F5),
          Color(0xFFF5F7F9)
        ],
        stops: [0.0, 0.3, 0.7, 1.0],
      ).createShader(Rect.fromLTWH(0, 0, size.width, size.height));
    canvas.drawRect(Rect.fromLTWH(0, 0, size.width, size.height), bgPaint);

    _drawMarbleVeins(canvas, size, seed: 1, tint: const Color(0xFF3C5276));
    _drawMarbleVeins(canvas, size, seed: 2, tint: const Color(0xFF8A97AC));
    _drawMarbleVeins(canvas, size, seed: 3, tint: const Color(0xFFA3AEBE));
    _drawMarbleVeins(canvas, size, seed: 4, tint: const Color(0xFF5C6E8C));
    _drawMarbleVeins(canvas, size, seed: 5, tint: const Color(0xFF4C6286));

    _drawSoftGlow(canvas, size,
        dx: size.width * 0.12,
        dy: size.height * 0.06,
        radius: size.width * 0.65,
        color: const Color(0xFF3C5276),
        opacity: 0.06);
    _drawSoftGlow(canvas, size,
        dx: size.width * 0.88,
        dy: size.height * 0.88,
        radius: size.width * 0.55,
        color: const Color(0xFF3C5276),
        opacity: 0.07);
    _drawSoftGlow(canvas, size,
        dx: size.width * 0.5,
        dy: size.height * 0.5,
        radius: size.width * 0.4,
        color: const Color(0xFFE6EAF0),
        opacity: 0.08);
  }

  void _drawMarbleVeins(Canvas canvas, Size size,
      {required int seed, required Color tint}) {
    final rng = math.Random(seed * 37 + 13);
    final int count = 4 + rng.nextInt(4);
    for (int i = 0; i < count; i++) {
      final double startX =
          rng.nextDouble() * size.width * 1.5 - size.width * 0.25;
      final double startY = rng.nextDouble() * size.height * 0.4;
      final path = Path();
      path.moveTo(startX, startY);
      double cx = startX, cy = startY;
      final int segments = 5 + rng.nextInt(6);
      for (int j = 0; j < segments; j++) {
        final double dx = (rng.nextDouble() - 0.35) * size.width * 0.3;
        final double dy =
            rng.nextDouble() * size.height * 0.22 + size.height * 0.04;
        final double cp1x = cx + (rng.nextDouble() - 0.5) * size.width * 0.1;
        final double cp1y = cy + dy * 0.45;
        cx += dx;
        cy += dy;
        path.quadraticBezierTo(cp1x, cp1y, cx, cy);
      }
      final double alpha = 0.06 + rng.nextDouble() * 0.12;
      canvas.drawPath(
          path,
          Paint()
            ..color = tint.withOpacity(alpha)
            ..strokeWidth = 0.5 + rng.nextDouble() * 1.6
            ..style = PaintingStyle.stroke
            ..strokeCap = StrokeCap.round
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 0.8));
      canvas.drawPath(
          path,
          Paint()
            ..color = Colors.white.withOpacity(0.35)
            ..strokeWidth = 0.4
            ..style = PaintingStyle.stroke);
    }
  }

  void _drawSoftGlow(Canvas canvas, Size size,
      {required double dx,
      required double dy,
      required double radius,
      required Color color,
      required double opacity}) {
    canvas.drawCircle(
      Offset(dx, dy),
      radius,
      Paint()
        ..shader = RadialGradient(
          colors: [color.withOpacity(opacity), Colors.transparent],
        ).createShader(Rect.fromCircle(center: Offset(dx, dy), radius: radius)),
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
