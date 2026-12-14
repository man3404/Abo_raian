import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';

class _C {
  static const Color goldPrimary = Color(0xFFCB9F2B);
  // ignore: unused_field
  static const Color goldDark = Color(0xFF8A6A10);
  static const Color goldText = Color(0xFF7A5500);

  static const Color whiteBg = Color(0xFFF5F5F5);
  static const Color whiteCard = Color(0xFFFFFFFF);
  static const Color fieldBg = Color(0xFFF0F0F0);

  static const Color borderGray = Color(0xFFDDDDDD);

  static const Color textDark = Color(0xFF111111);
  // ignore: unused_field
  static const Color textBody = Color(0xFF444444);
  static const Color textHint = Color(0xFF999999);
  static const Color textSub = Color(0xFF666666);
}

class ForgotPasswordPage extends StatefulWidget {
  const ForgotPasswordPage({super.key});

  @override
  State<ForgotPasswordPage> createState() => _ForgotPasswordPageState();
}

class _ForgotPasswordPageState extends State<ForgotPasswordPage>
    with TickerProviderStateMixin {
  final _emailController = TextEditingController();

  bool _isLoading = false;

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
    _emailController.dispose();

    _fadeController.dispose();
    _slideController.dispose();

    super.dispose();
  }

  Future<void> resetPassword() async {
    if (_emailController.text.trim().isEmpty) {
      _showSnack(
        "أدخل البريد الإلكتروني",
        Colors.red.shade700,
      );
      return;
    }

    setState(() => _isLoading = true);

    try {
      await FirebaseAuth.instance.sendPasswordResetEmail(
        email: _emailController.text.trim(),
      );

      if (mounted) {
        _showSnack(
          "تم إرسال رابط الاستعادة إلى بريدك ✓",
          Colors.green.shade700,
        );

        Navigator.pop(context);
      }
    } on FirebaseAuthException catch (e) {
      _showSnack(
        e.message ?? "حدث خطأ",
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
                        Icons.lock_reset_rounded,
                        size: 42,
                        color: Color(0xFF4A3000),
                      ),
                    ),

                    const SizedBox(height: 18),

                    // العنوان
                    const Text(
                      "استعادة كلمة المرور",
                      style: TextStyle(
                        fontSize: 30,
                        fontWeight: FontWeight.w900,
                        color: _C.textDark,
                      ),
                    ),

                    const SizedBox(height: 6),

                    const Text(
                      "أدخل بريدك الإلكتروني لإرسال رابط إعادة التعيين",
                      textAlign: TextAlign.center,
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
                            color: Colors.black.withOpacity(0.07),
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
                                  "استعادة",
                                  style: TextStyle(
                                    color: _C.goldText,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                              const Text(
                                "إعادة التعيين",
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
                              "أدخل بريدك الإلكتروني للمتابعة",
                              style: TextStyle(
                                color: _C.textSub,
                                fontSize: 13.5,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),

                          const SizedBox(height: 22),

                          // حقل البريد
                          TextField(
                            controller: _emailController,
                            keyboardType: TextInputType.emailAddress,
                            textAlign: TextAlign.right,
                            textDirection: TextDirection.rtl,
                            style: const TextStyle(
                              color: _C.textDark,
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                            ),
                            decoration: InputDecoration(
                              hintText: "البريد الإلكتروني",
                              hintStyle: const TextStyle(
                                color: _C.textHint,
                                fontSize: 14,
                                fontWeight: FontWeight.w400,
                              ),
                              prefixIcon: const Icon(
                                Icons.alternate_email_rounded,
                                color: _C.goldPrimary,
                                size: 21,
                              ),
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
                          ),

                          const SizedBox(height: 24),

                          // زر الإرسال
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
                                  onTap: resetPassword,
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
                                    child: Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      children: const [
                                        Icon(
                                          Icons.send_rounded,
                                          color: _C.goldText,
                                          size: 20,
                                        ),
                                        SizedBox(width: 10),
                                        Text(
                                          "إرسال رابط الاستعادة",
                                          style: TextStyle(
                                            fontSize: 16,
                                            fontWeight: FontWeight.w900,
                                            color: _C.goldText,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),

                          const SizedBox(height: 20),

                          // العودة
                          Center(
                            child: GestureDetector(
                              onTap: () => Navigator.pop(context),
                              child: const Text(
                                "العودة لتسجيل الدخول",
                                style: TextStyle(
                                  color: _C.goldPrimary,
                                  fontWeight: FontWeight.w800,
                                  fontSize: 14,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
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
}
