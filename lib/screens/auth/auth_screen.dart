import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../../data/iso_countries.dart';
import '../../providers/app_state.dart';
import '../../services/registration_validation.dart';
import '../../theme/vox_theme.dart';
import '../../widgets/country_picker_sheet.dart';

class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  bool _isSignUp = false;
  bool _isSubmitting = false;
  bool _obscurePassword = true;

  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _nameController = TextEditingController();
  final _ageController = TextEditingController(text: '18');
  bool _termsAccepted = false;
  IsoCountry? _selectedCountry;

  String? _localErrorMessage;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    _nameController.dispose();
    _ageController.dispose();
    super.dispose();
  }


  Future<void> _signInWithGoogle() async {
    if (_isSubmitting) return;
    setState(() {
      _isSubmitting = true;
      _localErrorMessage = null;
    });

    final appState = context.read<AppState>();
    appState.clearAuthError();
    final success = await appState.signInWithGoogle();

    if (!mounted) return;
    setState(() {
      _isSubmitting = false;
      if (!success) {
        _localErrorMessage =
            appState.authErrorMessage ?? 'Google sign-in failed. Please try again.';
      }
    });

    if (!success) {
      ScaffoldMessenger.of(context).hideCurrentSnackBar();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            appState.authErrorMessage ?? 'Google sign-in failed. Please try again.',
          ),
          backgroundColor: const Color(0xFFEF4444),
          behavior: SnackBarBehavior.floating,
          duration: const Duration(seconds: 4),
        ),
      );
    }
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    if (_isSignUp && !_termsAccepted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('You must agree to the Terms of Service & Privacy Policy to register.'),
          backgroundColor: const Color(0xFFEF4444),
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
      );
      return;
    }

    setState(() {
      _isSubmitting = true;
      _localErrorMessage = null;
    });

    final appState = context.read<AppState>();
    appState.clearAuthError();

    bool success = false;
    try {
      if (_isSignUp) {
        final ageVal = int.tryParse(_ageController.text.trim());
        success = await appState.signUp(
          _emailController.text.trim(),
          _passwordController.text,
          _nameController.text.trim(),
          age: ageVal,
          countryCode: _selectedCountry?.code,
        );
      } else {
        success = await appState.signIn(
          _emailController.text.trim(),
          _passwordController.text,
        );
      }
    } catch (e) {
      success = false;
    } finally {
      if (mounted) {
        setState(() {
          _isSubmitting = false;
          if (!success) {
            _localErrorMessage = appState.authErrorMessage ?? 'Authentication failed. Please verify credentials.';
          }
        });

        if (!success) {
          final errorMsg = appState.authErrorMessage ?? 'Authentication failed. Please try again.';
          ScaffoldMessenger.of(context).hideCurrentSnackBar();
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Row(
                children: [
                  const Icon(Icons.error_outline_rounded, color: Colors.white, size: 20),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      errorMsg,
                      style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w500),
                    ),
                  ),
                ],
              ),
              backgroundColor: const Color(0xFFEF4444),
              behavior: SnackBarBehavior.floating,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              duration: const Duration(seconds: 4),
            ),
          );
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Container(
        decoration: const BoxDecoration(
          gradient: VoxTheme.backgroundGradient, // #0F0C20 to #1A1235
        ),
        child: Stack(
          children: [
            // Top ambient neon halo
            Positioned(
              top: -80,
              left: MediaQuery.of(context).size.width / 2 - 140,
              child: Container(
                width: 280,
                height: 280,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: const Color(0xFF8A2BE2).withValues(alpha: 0.22),
                ),
              ),
            ),
            // Bottom ambient neon cyan halo
            Positioned(
              bottom: -100,
              right: -50,
              child: Container(
                width: 240,
                height: 240,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: const Color(0xFF00E5FF).withValues(alpha: 0.12),
                ),
              ),
            ),

            SafeArea(
              child: Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 420),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // App Logo & Header
                        Center(
                          child: Container(
                            width: 64,
                            height: 64,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(20),
                              gradient: const LinearGradient(
                                colors: [Color(0xFF8A2BE2), Color(0xFF4F46E5), Color(0xFF00E5FF)],
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: const Color(0xFF8A2BE2).withValues(alpha: 0.4),
                                  blurRadius: 18,
                                  offset: const Offset(0, 4),
                                ),
                              ],
                            ),
                            child: const Icon(Icons.radio_rounded, color: Colors.white, size: 34),
                          ),
                        ),
                        const SizedBox(height: 16),

                        const Center(
                          child: Text(
                            'VOX LIVE',
                            style: TextStyle(
                              fontSize: 26,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 2.0,
                              color: Colors.white,
                            ),
                          ),
                        ),
                        const SizedBox(height: 4),
                        const Center(
                          child: Text(
                            'Social Voice Lounges & Live Stages',
                            style: TextStyle(
                              fontSize: 13,
                              color: Color(0xFF94A3B8),
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                        const SizedBox(height: 28),

                        // Auth Card
                        Container(
                          padding: const EdgeInsets.all(22),
                          decoration: BoxDecoration(
                            color: const Color(0xFF161033).withValues(alpha: 0.92),
                            borderRadius: BorderRadius.circular(24),
                            border: Border.all(color: Colors.white.withValues(alpha: 0.12), width: 1),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.4),
                                blurRadius: 20,
                                offset: const Offset(0, 8),
                              ),
                            ],
                          ),
                          child: Form(
                            key: _formKey,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                // Tab Switcher: Sign In vs Sign Up
                                Container(
                                  padding: const EdgeInsets.all(4),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFF0D0A1C),
                                    borderRadius: BorderRadius.circular(14),
                                    border: Border.all(color: Colors.white10),
                                  ),
                                  child: Row(
                                    children: [
                                      Expanded(
                                        child: GestureDetector(
                                          onTap: () {
                                            if (_isSignUp) {
                                              setState(() {
                                                _isSignUp = false;
                                                _localErrorMessage = null;
                                              });
                                            }
                                          },
                                          child: Container(
                                            padding: const EdgeInsets.symmetric(vertical: 10),
                                            decoration: BoxDecoration(
                                              borderRadius: BorderRadius.circular(10),
                                              color: !_isSignUp ? const Color(0xFF8A2BE2) : Colors.transparent,
                                            ),
                                            alignment: Alignment.center,
                                            child: Text(
                                              'Sign In',
                                              style: TextStyle(
                                                color: !_isSignUp ? Colors.white : Colors.white60,
                                                fontWeight: FontWeight.bold,
                                                fontSize: 13,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                      Expanded(
                                        child: GestureDetector(
                                          onTap: () {
                                            if (!_isSignUp) {
                                              setState(() {
                                                _isSignUp = true;
                                                _localErrorMessage = null;
                                              });
                                            }
                                          },
                                          child: Container(
                                            padding: const EdgeInsets.symmetric(vertical: 10),
                                            decoration: BoxDecoration(
                                              borderRadius: BorderRadius.circular(10),
                                              color: _isSignUp ? const Color(0xFF8A2BE2) : Colors.transparent,
                                            ),
                                            alignment: Alignment.center,
                                            child: Text(
                                              'Register',
                                              style: TextStyle(
                                                color: _isSignUp ? Colors.white : Colors.white60,
                                                fontWeight: FontWeight.bold,
                                                fontSize: 13,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 20),

                                // Error message banner
                                if (_localErrorMessage != null) ...[
                                  Container(
                                    padding: const EdgeInsets.all(12),
                                    margin: const EdgeInsets.only(bottom: 16),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFF43F5E).withValues(alpha: 0.15),
                                      borderRadius: BorderRadius.circular(12),
                                      border: Border.all(color: const Color(0xFFF43F5E).withValues(alpha: 0.4)),
                                    ),
                                    child: Row(
                                      children: [
                                        const Icon(Icons.error_outline_rounded, color: Color(0xFFF43F5E), size: 18),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          child: Text(
                                            _localErrorMessage!,
                                            style: const TextStyle(color: Color(0xFFFFB4C2), fontSize: 12),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],

                                // Name field (Register only)
                                if (_isSignUp) ...[
                                  TextFormField(
                                    controller: _nameController,
                                    style: const TextStyle(color: Colors.white, fontSize: 14),
                                    decoration: _inputDecoration(
                                      label: 'Display Name',
                                      hint: 'e.g. Aria Star',
                                      icon: Icons.person_outline_rounded,
                                    ),
                                    validator: (val) =>
                                        RegistrationValidation.validateDisplayNameError(val),
                                  ),
                                  const SizedBox(height: 14),
                                ],

                                // Email field
                                TextFormField(
                                  controller: _emailController,
                                  keyboardType: TextInputType.emailAddress,
                                  style: const TextStyle(color: Colors.white, fontSize: 14),
                                  decoration: _inputDecoration(
                                    label: 'Email Address',
                                    hint: 'name@example.com',
                                    icon: Icons.email_outlined,
                                  ),
                                  validator: (val) =>
                                      RegistrationValidation.validateEmailError(val),
                                ),
                                const SizedBox(height: 14),

                                // Password field
                                TextFormField(
                                  controller: _passwordController,
                                  obscureText: _obscurePassword,
                                  style: const TextStyle(color: Colors.white, fontSize: 14),
                                  decoration: _inputDecoration(
                                    label: 'Password',
                                    hint: '••••••••',
                                    icon: Icons.lock_outline_rounded,
                                    suffixIcon: IconButton(
                                      icon: Icon(
                                        _obscurePassword ? Icons.visibility_off_rounded : Icons.visibility_rounded,
                                        color: Colors.white38,
                                        size: 18,
                                      ),
                                      onPressed: () => setState(() => _obscurePassword = !_obscurePassword),
                                    ),
                                  ),
                                  validator: (val) {
                                    if (val == null || val.isEmpty) {
                                      return 'Please enter your password';
                                    }
                                    if (val.length < 6) {
                                      return 'Password must be at least 6 characters';
                                    }
                                    return null;
                                  },
                                ),
                                const SizedBox(height: 14),

                                // Self-declared Age & Terms Checkbox (Registration only)
                                if (_isSignUp) ...[
                                  TextFormField(
                                    controller: _ageController,
                                    keyboardType: TextInputType.number,
                                    style: const TextStyle(color: Colors.white, fontSize: 14),
                                    decoration: _inputDecoration(
                                      label: 'Self-declared Age (Must be 13+)',
                                      hint: '18',
                                      icon: Icons.cake_outlined,
                                    ),
                                    validator: (val) =>
                                        RegistrationValidation.validateAgeTextError(val),
                                  ),
                                  const SizedBox(height: 6),
                                  const Padding(
                                    padding: EdgeInsets.symmetric(horizontal: 4),
                                    child: Text(
                                      'Note: Age is self-declared upon registration. VOX LIVE requires users to be at least 13 years of age.',
                                      style: TextStyle(color: Colors.white54, fontSize: 10, height: 1.3),
                                    ),
                                  ),
                                  const SizedBox(height: 12),

                                  // Country / Region selector (ISO-3166-1 alpha-2)
                                  InkWell(
                                    borderRadius: BorderRadius.circular(14),
                                    onTap: () async {
                                      final picked = await CountryPickerSheet.show(
                                        context,
                                        selectedCode: _selectedCountry?.code,
                                        allowWorldwide: false,
                                        title: 'Select Your Country / Region',
                                      );
                                      if (picked != null && mounted) {
                                        setState(() => _selectedCountry = picked);
                                      }
                                    },
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFF0D0A1C),
                                        borderRadius: BorderRadius.circular(14),
                                        border: Border.all(
                                          color: _selectedCountry != null
                                              ? const Color(0xFF00E5FF).withValues(alpha: 0.55)
                                              : Colors.white10,
                                        ),
                                      ),
                                      child: Row(
                                        children: [
                                          const Icon(Icons.public_rounded, color: Color(0xFF8A2BE2), size: 18),
                                          const SizedBox(width: 12),
                                          Expanded(
                                            child: Text(
                                              _selectedCountry != null
                                                  ? '${_selectedCountry!.flagEmoji} ${_selectedCountry!.name} (${_selectedCountry!.code})'
                                                  : 'Country / Region (Optional)',
                                              style: TextStyle(
                                                color: _selectedCountry != null ? Colors.white : const Color(0xFF94A3B8),
                                                fontSize: 13,
                                              ),
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                          ),
                                          if (_selectedCountry != null)
                                            GestureDetector(
                                              onTap: () => setState(() => _selectedCountry = null),
                                              child: const Padding(
                                                padding: EdgeInsets.only(right: 6),
                                                child: Icon(Icons.close_rounded, color: Colors.white54, size: 16),
                                              ),
                                            ),
                                          const Icon(Icons.keyboard_arrow_down_rounded, color: Colors.white54, size: 20),
                                        ],
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 10),

                                  CheckboxListTile(
                                    value: _termsAccepted,
                                    onChanged: (val) => setState(() => _termsAccepted = val ?? false),
                                    activeColor: const Color(0xFF8A2BE2),
                                    title: const Text(
                                      'I accept the Terms of Service & Privacy Policy, and affirm that I am at least 13 years of age.',
                                      style: TextStyle(color: Colors.white70, fontSize: 11, height: 1.3),
                                    ),
                                    controlAffinity: ListTileControlAffinity.leading,
                                    contentPadding: EdgeInsets.zero,
                                  ),
                                  const SizedBox(height: 14),
                                ] else ...[
                                  const SizedBox(height: 10),
                                ],

                                // Submit Button
                                Container(
                                  height: 48,
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(14),
                                    gradient: const LinearGradient(
                                      colors: [Color(0xFF8A2BE2), Color(0xFF6366F1), Color(0xFF00E5FF)],
                                    ),
                                    boxShadow: [
                                      BoxShadow(
                                        color: const Color(0xFF8A2BE2).withValues(alpha: 0.4),
                                        blurRadius: 12,
                                        offset: const Offset(0, 4),
                                      ),
                                    ],
                                  ),
                                  child: ElevatedButton(
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: Colors.transparent,
                                      shadowColor: Colors.transparent,
                                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                                    ),
                                    onPressed: _isSubmitting ? null : _submit,
                                    child: _isSubmitting
                                        ? const SizedBox(
                                            width: 22,
                                            height: 22,
                                            child: CircularProgressIndicator(strokeWidth: 2.2, color: Colors.white),
                                          )
                                        : Text(
                                            _isSignUp ? 'Create Account' : 'Sign In',
                                            style: const TextStyle(
                                              color: Colors.white,
                                              fontSize: 15,
                                              fontWeight: FontWeight.bold,
                                              letterSpacing: 0.5,
                                            ),
                                          ),
                                  ),
                                ),

                                if (!_isSignUp) ...[
                                  const SizedBox(height: 14),
                                  Row(
                                    children: [
                                      const Expanded(child: Divider(color: Colors.white12)),
                                      Padding(
                                        padding: const EdgeInsets.symmetric(horizontal: 12),
                                        child: Text(
                                          'OR',
                                          style: TextStyle(
                                            color: Colors.white38,
                                            fontSize: 10,
                                            fontWeight: FontWeight.bold,
                                            letterSpacing: 1,
                                          ),
                                        ),
                                      ),
                                      const Expanded(child: Divider(color: Colors.white12)),
                                    ],
                                  ),
                                  const SizedBox(height: 14),
                                  SizedBox(
                                    height: 46,
                                    child: OutlinedButton.icon(
                                      onPressed: _isSubmitting ? null : _signInWithGoogle,
                                      style: OutlinedButton.styleFrom(
                                        foregroundColor: Colors.white,
                                        side: const BorderSide(color: Colors.white24),
                                        shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(14),
                                        ),
                                      ),
                                      icon: const Text(
                                        'G',
                                        style: TextStyle(
                                          color: Color(0xFF4285F4),
                                          fontSize: 21,
                                          fontWeight: FontWeight.w900,
                                        ),
                                      ),
                                      label: const Text(
                                        'Continue with Google',
                                        style: TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 20),

                        // Security notice footer
                        const Center(
                          child: Text(
                            '🛡️ Secured with Firebase Authentication & Cloud Firestore',
                            style: TextStyle(
                              color: Color(0xFF64748B),
                              fontSize: 11,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  InputDecoration _inputDecoration({
    required String label,
    required String hint,
    required IconData icon,
    Widget? suffixIcon,
  }) {
    return InputDecoration(
      labelText: label,
      hintText: hint,
      prefixIcon: Icon(icon, color: const Color(0xFF8A2BE2), size: 18),
      suffixIcon: suffixIcon,
      labelStyle: const TextStyle(color: Color(0xFF94A3B8), fontSize: 13),
      hintStyle: const TextStyle(color: Colors.white24, fontSize: 13),
      filled: true,
      fillColor: const Color(0xFF0D0A1C),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: Colors.white10),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: Colors.white10),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: Color(0xFF8A2BE2), width: 1.5),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: Color(0xFFF43F5E), width: 1.2),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: Color(0xFFF43F5E), width: 1.5),
      ),
    );
  }
}
