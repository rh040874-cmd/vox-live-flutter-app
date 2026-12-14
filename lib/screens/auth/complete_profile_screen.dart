import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../../data/iso_countries.dart';
import '../../providers/app_state.dart';
import '../../services/registration_validation.dart';
import '../../theme/vox_theme.dart';
import '../../widgets/country_picker_sheet.dart';

/// Shown only when an authenticated Firebase Auth user has no Firestore profile
/// and no durable recovery metadata was found on this device. Prompts the user
/// to explicitly provide their display name, age, and optional country rather than
/// silently fabricating profile defaults.
class CompleteProfileScreen extends StatefulWidget {
  const CompleteProfileScreen({super.key});

  @override
  State<CompleteProfileScreen> createState() => _CompleteProfileScreenState();
}

class _CompleteProfileScreenState extends State<CompleteProfileScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  final TextEditingController _ageController = TextEditingController();
  IsoCountry? _selectedCountry;
  bool _isSubmitting = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    final suggested = context.read<AppState>().incompleteProfileSuggestedName ?? '';
    _nameController = TextEditingController(text: suggested.trim());
  }

  @override
  void dispose() {
    _nameController.dispose();
    _ageController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    final parsedAge = int.tryParse(_ageController.text.trim());
    if (parsedAge == null) return;

    setState(() {
      _isSubmitting = true;
      _errorMessage = null;
    });

    final appState = context.read<AppState>();
    final ok = await appState.completeIncompleteProfile(
      displayName: _nameController.text.trim(),
      age: parsedAge,
      countryCode: _selectedCountry?.code,
    );

    if (!mounted) return;
    setState(() {
      _isSubmitting = false;
      if (!ok) {
        _errorMessage =
            appState.authErrorMessage ?? 'Unable to save your profile. Please try again.';
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final appState = context.read<AppState>();
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Container(
        decoration: const BoxDecoration(
          gradient: VoxTheme.backgroundGradient,
        ),
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: Container(
                  padding: const EdgeInsets.all(22),
                  decoration: BoxDecoration(
                    color: const Color(0xFF161033).withValues(alpha: 0.94),
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(color: Colors.white.withValues(alpha: 0.12)),
                  ),
                  child: Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const Text(
                          'Complete Your Profile',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                          ),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 8),
                        const Text(
                          'Your previous signup did not finish saving your profile details. Please confirm your name, age, and optional country to continue.',
                          style: TextStyle(color: Color(0xFF94A3B8), fontSize: 12, height: 1.4),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 18),
                        if (_errorMessage != null) ...[
                          Container(
                            padding: const EdgeInsets.all(12),
                            margin: const EdgeInsets.only(bottom: 14),
                            decoration: BoxDecoration(
                              color: const Color(0xFFF43F5E).withValues(alpha: 0.15),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: const Color(0xFFF43F5E).withValues(alpha: 0.4)),
                            ),
                            child: Text(
                              _errorMessage!,
                              style: const TextStyle(color: Color(0xFFFFB4C2), fontSize: 12),
                            ),
                          ),
                        ],
                        TextFormField(
                          controller: _nameController,
                          style: const TextStyle(color: Colors.white, fontSize: 14),
                          decoration: InputDecoration(
                            labelText: 'Display Name',
                            hintText: 'Max 50 characters',
                            labelStyle: const TextStyle(color: Color(0xFF94A3B8), fontSize: 13),
                            filled: true,
                            fillColor: const Color(0xFF0D0A1C),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(14),
                              borderSide: const BorderSide(color: Colors.white10),
                            ),
                          ),
                          validator: (val) =>
                              RegistrationValidation.validateDisplayNameError(val),
                        ),
                        const SizedBox(height: 14),
                        TextFormField(
                          controller: _ageController,
                          keyboardType: TextInputType.number,
                          style: const TextStyle(color: Colors.white, fontSize: 14),
                          decoration: InputDecoration(
                            labelText: 'Age (13–120)',
                            hintText: 'Enter your age',
                            labelStyle: const TextStyle(color: Color(0xFF94A3B8), fontSize: 13),
                            filled: true,
                            fillColor: const Color(0xFF0D0A1C),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(14),
                              borderSide: const BorderSide(color: Colors.white10),
                            ),
                          ),
                          validator: (val) => RegistrationValidation.validateAgeTextError(val),
                        ),
                        const SizedBox(height: 14),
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
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                            decoration: BoxDecoration(
                              color: const Color(0xFF0D0A1C),
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(color: Colors.white10),
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    _selectedCountry != null
                                        ? '${_selectedCountry!.flagEmoji} ${_selectedCountry!.name} (${_selectedCountry!.code})'
                                        : 'Country / Region (Optional)',
                                    style: TextStyle(
                                      color: _selectedCountry != null
                                          ? Colors.white
                                          : const Color(0xFF94A3B8),
                                      fontSize: 13,
                                    ),
                                  ),
                                ),
                                const Icon(Icons.keyboard_arrow_down_rounded, color: Colors.white54),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 18),
                        ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF8A2BE2),
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                          ),
                          onPressed: _isSubmitting ? null : _submit,
                          child: _isSubmitting
                              ? const SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                                )
                              : const Text('Save & Continue', style: TextStyle(fontWeight: FontWeight.bold)),
                        ),
                        const SizedBox(height: 10),
                        TextButton(
                          onPressed: _isSubmitting ? null : () => appState.signOut(),
                          child: const Text('Sign Out', style: TextStyle(color: Colors.white60)),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
