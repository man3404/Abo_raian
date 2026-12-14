import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class _C {
  static const Color goldPrimary = Color(0xFF1A2744);
  // ignore: unused_field
  static const Color goldDark = Color(0xFF1A2744);

  static const Color whiteBg = Color(0xFFF5F5F5);
  static const Color whiteCard = Color(0xFFFFFFFF);
  static const Color fieldBg = Color(0xFFF0F0F0);

  static const Color borderGray = Color(0xFFDDDDDD);

  static const Color textDark = Color(0xFF111111);
  static const Color textBody = Color(0xFF444444);
  static const Color textHint = Color(0xFF999999);
  static const Color textSub = Color(0xFF666666);
}

class SignUpPage extends StatefulWidget {
  const SignUpPage({super.key});

  @override
  State<SignUpPage> createState() => _SignUpPageState();
}

class _SignUpPageState extends State<SignUpPage> with TickerProviderStateMixin {
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();

  bool _isLoading = false;
  bool _obscurePassword = true;
  bool _obscureConfirmPassword = true;

  late AnimationController _fadeController;
  late AnimationController _slideController;

  late Animation<double> _fadeAnimation;
  late Animation<Offset> _slideAnimation;

  @override
  void initState() {
    super.initState();

    _fadeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );

    _slideController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 700),
    );

    _fadeAnimation =
        CurvedAnimation(parent: _fadeController, curve: Curves.easeInOut);

    _slideAnimation =
        Tween<Offset>(begin: const Offset(0, 0.06), end: Offset.zero).animate(
      CurvedAnimation(
        parent: _slideController,
        curve: Curves.easeOutCubic,
      ),
    );

    _fadeController.forward();
    _slideController.forward();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();

    _fadeController.dispose();
    _slideController.dispose();

    super.dispose();
  }

  Future<void> signUp() async {
    if (_passwordController.text != _confirmPasswordController.text) {
      _showSnack(
        "كلمات المرور غير متطابقة",
        Colors.red.shade700,
      );
      return;
    }

    if (_nameController.text.isEmpty ||
        _emailController.text.isEmpty ||
        _passwordController.text.isEmpty ||
        _confirmPasswordController.text.isEmpty) {
      _showSnack(
        "يرجى تعبئة جميع الحقول",
        Colors.red.shade700,
      );
      return;
    }

    setState(() => _isLoading = true);

    try {
      final cred = await FirebaseAuth.instance.createUserWithEmailAndPassword(
        email: _emailController.text.trim(),
        password: _passwordController.text.trim(),
      );

      final now = DateTime.now();
      final endDate = now.add(const Duration(days: 365)); // اشتراك سنة كاملة

      await FirebaseFirestore.instance
          .collection('users')
          .doc(cred.user!.uid)
          .set({
        'name': _nameController.text.trim(),
        'email': _emailController.text.trim(),
        'role': 'user',
        'isBlocked': false,
        'createdAt': FieldValue.serverTimestamp(),
        'lastLogin': FieldValue.serverTimestamp(),
        // حقول الاشتراك التلقائي
        'subscriptionPlan': 'yearly',
        'subscriptionStatus': 'active',
        'subscriptionStart': Timestamp.fromDate(now),
        'subscriptionEnd': Timestamp.fromDate(endDate),
      });

      await cred.user!.updateDisplayName(
        _nameController.text.trim(),
      );

      await FirebaseAuth.instance.signOut();

      if (mounted) {
        _showSnack(
          "تم إنشاء الحساب بنجاح ✓",
          Colors.green.shade700,
        );

        Navigator.pop(context);
      }
    } on FirebaseAuthException catch (e) {
      _showSnack(
        e.message ?? "حدث خطأ",
        Colors.red.shade700,
      );
    } catch (e) {
      _showSnack(
        e.toString(),
        Colors.red.shade700,
      );
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  void _showSnack(String msg, Color color) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          msg,
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.w700,
          ),
        ),
        backgroundColor: color,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
        ),
        margin: const EdgeInsets.all(16),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _C.whiteBg,
      body: FadeTransition(
        opacity: _fadeAnimation,
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(
                horizontal: 24,
                vertical: 24,
              ),
              child: SlideTransition(
                position: _slideAnimation,
                child: Column(
                  children: [
                    const SizedBox(height: 20),

                    // الشعار
                    Container(
                      width: 82,
                      height: 82,
                      decoration: BoxDecoration(
                        color: _C.goldPrimary,
                        borderRadius: BorderRadius.circular(22),
                        boxShadow: [
                          BoxShadow(
                            color: _C.goldPrimary.withOpacity(0.40),
                            blurRadius: 22,
                            offset: const Offset(0, 8),
                          ),
                        ],
                      ),
                      child: const Icon(
                        Icons.person_add_alt_1_rounded,
                        size: 42,
                        color: Color.fromRGBO(234, 233, 231, 1),
                      ),
                    ),

                    const SizedBox(height: 18),

                    // العنوان
                    const Text(
                      "إنشاء حساب",
                      style: TextStyle(
                        fontSize: 30,
                        fontWeight: FontWeight.w900,
                        color: _C.textDark,
                        letterSpacing: 1,
                      ),
                    ),

                    const SizedBox(height: 6),

                    const Text(
                      "أنشئ حسابك وابدأ بإدارة عقاراتك بسهولة",
                      style: TextStyle(
                        color: _C.textSub,
                        fontSize: 13.5,
                        fontWeight: FontWeight.w500,
                      ),
                    ),

                    const SizedBox(height: 32),

                    // البطاقة
                    Container(
                      padding: const EdgeInsets.fromLTRB(
                        22,
                        26,
                        22,
                        22,
                      ),
                      decoration: BoxDecoration(
                        color: _C.whiteCard,
                        borderRadius: BorderRadius.circular(26),
                        border: Border.all(
                          color: _C.borderGray,
                          width: 1,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: const Color.fromARGB(255, 246, 244, 244)
                                .withOpacity(0.07),
                            blurRadius: 28,
                            offset: const Offset(0, 10),
                          ),
                        ],
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          // عنوان البطاقة
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 6,
                                ),
                                decoration: BoxDecoration(
                                  color: _C.goldPrimary,
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: const Text(
                                  "تسجيل",
                                  style: TextStyle(
                                    color: Color.fromARGB(255, 233, 235, 238),
                                    fontSize: 12,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                              const Text(
                                "بيانات الحساب",
                                style: TextStyle(
                                  color: _C.textDark,
                                  fontSize: 22,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                            ],
                          ),

                          const SizedBox(height: 6),

                          const Align(
                            alignment: Alignment.centerRight,
                            child: Text(
                              "أدخل بياناتك لإنشاء حساب جديد",
                              style: TextStyle(
                                color: _C.textSub,
                                fontSize: 13.5,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),

                          const SizedBox(height: 22),

                          // الاسم
                          _buildField(
                            controller: _nameController,
                            hint: "الاسم الكامل",
                            icon: Icons.person_outline_rounded,
                          ),

                          const SizedBox(height: 14),

                          // البريد
                          _buildField(
                            controller: _emailController,
                            hint: "البريد الإلكتروني",
                            icon: Icons.alternate_email_rounded,
                            keyboardType: TextInputType.emailAddress,
                          ),

                          const SizedBox(height: 14),

                          // كلمة المرور
                          _buildField(
                            controller: _passwordController,
                            hint: "كلمة المرور",
                            icon: Icons.lock_outline_rounded,
                            obscure: _obscurePassword,
                            suffix: IconButton(
                              icon: Icon(
                                _obscurePassword
                                    ? Icons.visibility_outlined
                                    : Icons.visibility_off_outlined,
                                color: _C.textSub,
                                size: 20,
                              ),
                              onPressed: () {
                                setState(() {
                                  _obscurePassword = !_obscurePassword;
                                });
                              },
                            ),
                          ),

                          const SizedBox(height: 14),

                          // تأكيد كلمة المرور
                          _buildField(
                            controller: _confirmPasswordController,
                            hint: "تأكيد كلمة المرور",
                            icon: Icons.lock_reset_outlined,
                            obscure: _obscureConfirmPassword,
                            suffix: IconButton(
                              icon: Icon(
                                _obscureConfirmPassword
                                    ? Icons.visibility_outlined
                                    : Icons.visibility_off_outlined,
                                color: _C.textSub,
                                size: 20,
                              ),
                              onPressed: () {
                                setState(() {
                                  _obscureConfirmPassword =
                                      !_obscureConfirmPassword;
                                });
                              },
                            ),
                          ),

                          const SizedBox(height: 24),

                          // زر إنشاء الحساب
                          _isLoading
                              ? const Center(
                                  child: SizedBox(
                                    width: 28,
                                    height: 28,
                                    child: CircularProgressIndicator(
                                      color: _C.goldPrimary,
                                      strokeWidth: 2.5,
                                    ),
                                  ),
                                )
                              : GestureDetector(
                                  onTap: signUp,
                                  child: Container(
                                    width: double.infinity,
                                    height: 54,
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(14),
                                      color: _C.goldPrimary,
                                      boxShadow: [
                                        BoxShadow(
                                          color:
                                              _C.goldPrimary.withOpacity(0.40),
                                          blurRadius: 18,
                                          offset: const Offset(0, 7),
                                        ),
                                      ],
                                    ),
                                    child: const Center(
                                      child: Text(
                                        "إنشاء الحساب",
                                        style: TextStyle(
                                          fontSize: 17,
                                          fontWeight: FontWeight.w900,
                                          color:
                                              Color.fromRGBO(234, 236, 241, 1),
                                          letterSpacing: 0.4,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 28),

                    // تسجيل الدخول
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Text(
                          "لديك حساب بالفعل؟ ",
                          style: TextStyle(
                            color: _C.textBody,
                            fontSize: 14,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        GestureDetector(
                          onTap: () => Navigator.pop(context),
                          child: const Text(
                            "تسجيل الدخول",
                            style: TextStyle(
                              color: Color.fromARGB(255, 19, 1, 106),
                              fontWeight: FontWeight.w800,
                              fontSize: 14,
                            ),
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 20),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  // ────────────────────────────────────────────
  // الحقول
  // ────────────────────────────────────────────
  Widget _buildField({
    required TextEditingController controller,
    required String hint,
    required IconData icon,
    bool obscure = false,
    Widget? suffix,
    TextInputType keyboardType = TextInputType.text,
  }) {
    return TextField(
      controller: controller,
      obscureText: obscure,
      keyboardType: keyboardType,
      textAlign: TextAlign.right,
      textDirection: TextDirection.rtl,
      style: const TextStyle(
        color: _C.textDark,
        fontSize: 15,
        fontWeight: FontWeight.w600,
      ),
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: const TextStyle(
          color: _C.textHint,
          fontSize: 14,
          fontWeight: FontWeight.w400,
        ),
        prefixIcon: Icon(
          icon,
          color: _C.goldPrimary,
          size: 21,
        ),
        suffixIcon: suffix,
        filled: true,
        fillColor: _C.fieldBg,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 18,
          vertical: 17,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(
            color: _C.borderGray,
            width: 1,
          ),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(
            color: _C.goldPrimary,
            width: 1.8,
          ),
        ),
      ),
    );
  }
}
