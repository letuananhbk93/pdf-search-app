import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> with TickerProviderStateMixin {
  static const Color _brand = Color(0xFFC00000);
  static const Color _brandHover = Color(0xFFA80000);
  static const Color _brandPressed = Color(0xFF8A0000);
  static const Color _ink = Color(0xFF1E1A19);
  static const Color _muted = Color(0xFF6B6B6B);
  static const TextStyle _labelStyle = TextStyle(
    fontSize: 13,
    fontWeight: FontWeight.w600,
    color: _ink,
  );
  static const TextStyle _inputStyle = TextStyle(fontSize: 15, color: _ink);
  static const OutlineInputBorder _fieldBorder = OutlineInputBorder(
    borderRadius: BorderRadius.all(Radius.circular(24)),
    borderSide: BorderSide(color: Color(0xFF5C5C5C)),
  );
  static const OutlineInputBorder _fieldFocusBorder = OutlineInputBorder(
    borderRadius: BorderRadius.all(Radius.circular(24)),
    borderSide: BorderSide(color: _brand, width: 1.5),
  );

  final TextEditingController _idController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  late final AnimationController _entranceController;
  late final AnimationController _shakeController;
  String? _errorMessage;
  bool _isLoading = false;
  bool _obscurePassword = true;
  bool _rememberMe = false;
  bool _didPrecache = false;

  @override
  void initState() {
    super.initState();
    _entranceController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 500),
    )..forward();
    _shakeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 400),
    );
    _loadRememberedId();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_didPrecache) return;
    _didPrecache = true;
    precacheImage(
      const AssetImage('assets/images/login_bg.webp'),
      context,
      onError: (_, _) {},
    );
  }

  Future<void> _loadRememberedId() async {
    final prefs = await SharedPreferences.getInstance();
    final rememberedId = prefs.getString('remembered_id');
    if (rememberedId == null || rememberedId.isEmpty || !mounted) return;
    setState(() {
      _idController.text = rememberedId;
      _rememberMe = true;
    });
  }

  void _login() async {
    if (_isLoading) return;
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    final id = _idController.text.trim();
    final password = _passwordController.text.trim();

    if (id == 'prodtlcvietnam' && password == 'TATNTDHK') {
      // Save user email to SharedPreferences
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('user_email', 'prodtlcvietnam@tlcvietnam.com');

      // Remember only the ID, never the password
      if (_rememberMe) {
        await prefs.setString('remembered_id', id);
      } else {
        await prefs.remove('remembered_id');
      }

      // Navigate to main screen
      if (mounted) {
        Navigator.pushReplacementNamed(context, '/main');
      }
    } else {
      setState(() {
        _errorMessage = 'Invalid ID or password';
        _isLoading = false;
      });
      _shakeController.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _idController.dispose();
    _passwordController.dispose();
    _entranceController.dispose();
    _shakeController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.sizeOf(context).width;
    final dpr = MediaQuery.devicePixelRatioOf(context);

    return Scaffold(
      body: Stack(
        fit: StackFit.expand,
        children: [
          // Base layer: paints instantly, before the photo has loaded
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0xFFA9D4F5), Color(0xFFF8FBFF)],
              ),
            ),
          ),
          Image.asset(
            'assets/images/login_bg.webp',
            fit: BoxFit.cover,
            gaplessPlayback: true,
            frameBuilder: (context, child, frame, wasSynchronouslyLoaded) {
              if (wasSynchronouslyLoaded) return child;
              return AnimatedOpacity(
                opacity: frame == null ? 0 : 1,
                duration: const Duration(milliseconds: 600),
                curve: Curves.easeOut,
                child: child,
              );
            },
            errorBuilder: (context, error, stackTrace) => const SizedBox.shrink(),
          ),
          const RepaintBoundary(
            child: CustomPaint(painter: _ArcsPainter()),
          ),
          SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: SizedBox(
                  width: math.min(400.0, screenWidth - 32),
                  child: AnimatedBuilder(
                    animation: Listenable.merge([_entranceController, _shakeController]),
                    child: _buildCard(dpr),
                    builder: (context, child) {
                      final entrance = Curves.easeOutCubic.transform(_entranceController.value);
                      final shake = _shakeController.value;
                      final dx = math.sin(shake * math.pi * 4) * 8 * (1 - shake);
                      return Transform.translate(
                        offset: Offset(dx, (1 - entrance) * 16),
                        child: child,
                      );
                    },
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCard(double dpr) {
    return RepaintBoundary(
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(28),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.08),
              blurRadius: 16,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(28),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
            child: Container(
              padding: const EdgeInsets.fromLTRB(28, 32, 28, 28),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.4),
                borderRadius: BorderRadius.circular(28),
                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.7),
                  width: 1.5,
                ),
              ),
              child: FadeTransition(
                opacity: _entranceController,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Center(child: _buildLogo(dpr)),
                    const SizedBox(height: 20),
                    const Text(
                      'Welcome back',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w600,
                        color: _ink,
                      ),
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'Please enter your details to sign in.',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 13, color: _muted),
                    ),
                    const SizedBox(height: 28),
                    AutofillGroup(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('ID', style: _labelStyle),
                          const SizedBox(height: 6),
                          TextField(
                            controller: _idController,
                            style: _inputStyle,
                            decoration: _fieldDecoration(hint: 'Enter your ID'),
                            autofillHints: const [AutofillHints.username],
                            textInputAction: TextInputAction.next,
                          ),
                          const SizedBox(height: 16),
                          const Text('Password', style: _labelStyle),
                          const SizedBox(height: 6),
                          TextField(
                            controller: _passwordController,
                            style: _inputStyle,
                            obscureText: _obscurePassword,
                            decoration: _fieldDecoration(
                              hint: 'Enter your password',
                              suffixIcon: IconButton(
                                tooltip: _obscurePassword ? 'Show password' : 'Hide password',
                                icon: Icon(
                                  _obscurePassword
                                      ? Icons.visibility_outlined
                                      : Icons.visibility_off_outlined,
                                  size: 20,
                                  color: _muted,
                                ),
                                onPressed: () =>
                                    setState(() => _obscurePassword = !_obscurePassword),
                              ),
                            ),
                            autofillHints: const [AutofillHints.password],
                            textInputAction: TextInputAction.done,
                            onSubmitted: (_) => _login(),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Checkbox(
                          value: _rememberMe,
                          activeColor: _brand,
                          visualDensity: VisualDensity.compact,
                          materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(4),
                          ),
                          onChanged: (value) => setState(() => _rememberMe = value ?? false),
                        ),
                        const SizedBox(width: 6),
                        GestureDetector(
                          onTap: () => setState(() => _rememberMe = !_rememberMe),
                          child: const Text(
                            'Remember me',
                            style: TextStyle(fontSize: 13, color: _ink),
                          ),
                        ),
                      ],
                    ),
                    AnimatedSwitcher(
                      duration: const Duration(milliseconds: 250),
                      child: _errorMessage == null
                          ? const SizedBox.shrink(key: ValueKey('no-error'))
                          : Padding(
                              key: ValueKey(_errorMessage),
                              padding: const EdgeInsets.only(top: 12),
                              child: Text(
                                _errorMessage!,
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  fontSize: 13,
                                  color: Color(0xFFB3261E),
                                ),
                              ),
                            ),
                    ),
                    const SizedBox(height: 20),
                    SizedBox(
                      height: 52,
                      child: ElevatedButton(
                        onPressed: _isLoading ? null : _login,
                        style: ButtonStyle(
                          backgroundColor: WidgetStateProperty.resolveWith((states) {
                            if (states.contains(WidgetState.pressed)) return _brandPressed;
                            if (states.contains(WidgetState.hovered)) return _brandHover;
                            return _brand;
                          }),
                          foregroundColor: const WidgetStatePropertyAll(Colors.white),
                          elevation: const WidgetStatePropertyAll(0),
                          shape: const WidgetStatePropertyAll(StadiumBorder()),
                        ),
                        child: _isLoading
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Text(
                                'Sign in',
                                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                              ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildLogo(double dpr) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 11),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(28),
      ),
      child: Image.asset(
        'assets/images/tlc_logo.png',
        height: 34,
        cacheHeight: (34 * dpr).round(),
        fit: BoxFit.contain,
      ),
    );
  }

  InputDecoration _fieldDecoration({required String hint, Widget? suffixIcon}) {
    return InputDecoration(
      hintText: hint,
      hintStyle: const TextStyle(color: Color(0xFF9E9E9E)),
      filled: true,
      fillColor: Colors.white.withValues(alpha: 0.5),
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
      suffixIcon: suffixIcon,
      border: _fieldBorder,
      enabledBorder: _fieldBorder,
      focusedBorder: _fieldFocusBorder,
    );
  }
}

// Thin concentric circles centred behind the card
class _ArcsPainter extends CustomPainter {
  const _ArcsPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = Colors.white.withValues(alpha: 0.25);
    for (final factor in const [0.42, 0.56, 0.7, 0.84]) {
      canvas.drawCircle(center, size.shortestSide * factor, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _ArcsPainter oldDelegate) => false;
}
