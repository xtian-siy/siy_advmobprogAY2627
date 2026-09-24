import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../models/login_type.dart';
import '../services/user_service.dart';
import '../widgets/custom_text.dart';

class SignUpScreen extends StatefulWidget {
  const SignUpScreen({super.key, this.initialLoginType = LoginType.firebase});

  final LoginType initialLoginType;

  @override
  State<SignUpScreen> createState() => _SignUpScreenState();
}

class _SignUpScreenState extends State<SignUpScreen> {
  final _formKey = GlobalKey<FormState>();
  final _firstNameController = TextEditingController();
  final _lastNameController = TextEditingController();
  final _ageController = TextEditingController();
  final _contactController = TextEditingController();
  final _usernameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();
  final _userService = UserService();

  late LoginType _loginType;
  bool _isLoading = false;
  bool _obscurePassword = true;
  bool _obscureConfirmation = true;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _loginType = widget.initialLoginType;
  }

  @override
  void dispose() {
    _firstNameController.dispose();
    _lastNameController.dispose();
    _ageController.dispose();
    _contactController.dispose();
    _usernameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  // Enhancement 2: validates every requested profile field, then lets
  // UserService create either a mock DummyJSON user or a Firebase account.
  Future<void> _createAccount() async {
    FocusScope.of(context).unfocus();
    setState(() => _errorMessage = null);
    if (!(_formKey.currentState?.validate() ?? false)) return;

    setState(() => _isLoading = true);
    try {
      await _userService.createAccount(
        loginType: _loginType,
        firstName: _firstNameController.text.trim(),
        lastName: _lastNameController.text.trim(),
        age: int.parse(_ageController.text.trim()),
        contactNo: _contactController.text.trim(),
        username: _usernameController.text.trim(),
        emailAddress: _emailController.text.trim(),
        password: _passwordController.text,
      );

      if (!mounted) return;
      final profileSyncWarning = _userService.profileSyncWarning;
      if (_loginType == LoginType.dummyJson) {
        await showDialog<void>(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('Dummy account created'),
            content: const Text(
              'DummyJSON simulates account creation but does not save the '
              'account on its server. This app will keep it as the active '
              'local session until you log out.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Continue'),
              ),
            ],
          ),
        );
      }

      if (!mounted) return;
      final messenger = ScaffoldMessenger.of(context);
      Navigator.pushNamedAndRemoveUntil(context, '/home', (route) => false);
      if (profileSyncWarning != null) {
        messenger.showSnackBar(SnackBar(content: Text(profileSyncWarning)));
      }
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _errorMessage = error.toString();
      });
    }
  }

  String? _requiredText(String? value, String fieldName) {
    if (value == null || value.trim().isEmpty) {
      return '$fieldName is required';
    }
    return null;
  }

  String? _validateEmail(String? value) {
    final requiredError = _requiredText(value, 'Email address');
    if (requiredError != null) return requiredError;
    if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(value!.trim())) {
      return 'Enter a valid email address';
    }
    return null;
  }

  String? _validatePassword(String? value) {
    if (value == null || value.isEmpty) return 'Password is required';
    if (value.length < 8) return 'Use at least 8 characters';
    if (!RegExp(r'[A-Za-z]').hasMatch(value) ||
        !RegExp(r'[0-9]').hasMatch(value)) {
      return 'Include at least one letter and one number';
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Create Account')),
      body: SafeArea(
        child: Form(
          key: _formKey,
          autovalidateMode: AutovalidateMode.onUserInteraction,
          child: ListView(
            padding: EdgeInsets.symmetric(horizontal: 20.w, vertical: 20.h),
            children: [
              CustomText(
                text: 'Sign up with',
                fontSize: 22.sp,
                fontWeight: FontWeight.bold,
              ),
              SizedBox(height: 6.h),
              Text(
                _loginType == LoginType.dummyJson
                    ? 'Creates a simulated user through dummyjson.com/users/add.'
                    : 'Creates a real email/password account in Firebase Auth.',
              ),
              SizedBox(height: 18.h),
              SegmentedButton<LoginType>(
                segments: LoginType.values
                    .map(
                      (type) => ButtonSegment<LoginType>(
                        value: type,
                        label: Text(type.label),
                      ),
                    )
                    .toList(),
                selected: {_loginType},
                onSelectionChanged: _isLoading
                    ? null
                    : (selection) {
                        setState(() {
                          _loginType = selection.first;
                          _errorMessage = null;
                        });
                      },
              ),
              if (_errorMessage != null) ...[
                SizedBox(height: 16.h),
                Container(
                  padding: EdgeInsets.all(12.r),
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.errorContainer,
                    borderRadius: BorderRadius.circular(10.r),
                  ),
                  child: Text(
                    _errorMessage!,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.onErrorContainer,
                    ),
                  ),
                ),
              ],
              SizedBox(height: 20.h),
              Row(
                children: [
                  Expanded(
                    child: _field(
                      controller: _firstNameController,
                      label: 'First name',
                      icon: Icons.person_outline,
                      validator: (value) => _requiredText(value, 'First name'),
                    ),
                  ),
                  SizedBox(width: 12.w),
                  Expanded(
                    child: _field(
                      controller: _lastNameController,
                      label: 'Last name',
                      icon: Icons.person_outline,
                      validator: (value) => _requiredText(value, 'Last name'),
                    ),
                  ),
                ],
              ),
              SizedBox(height: 14.h),
              _field(
                controller: _ageController,
                label: 'Age',
                icon: Icons.cake_outlined,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                validator: (value) {
                  final age = int.tryParse(value ?? '');
                  if (age == null) return 'Enter your age';
                  if (age < 13 || age > 120) {
                    return 'Age must be between 13 and 120';
                  }
                  return null;
                },
              ),
              SizedBox(height: 14.h),
              _field(
                controller: _contactController,
                label: 'Contact number',
                icon: Icons.phone_outlined,
                keyboardType: TextInputType.phone,
                validator: (value) {
                  final requiredError = _requiredText(value, 'Contact number');
                  if (requiredError != null) return requiredError;
                  final digits = value!.replaceAll(RegExp(r'\D'), '');
                  if (digits.length < 7 || digits.length > 15) {
                    return 'Enter a valid contact number';
                  }
                  return null;
                },
              ),
              SizedBox(height: 14.h),
              _field(
                controller: _usernameController,
                label: 'Username',
                icon: Icons.alternate_email,
                validator: (value) {
                  final requiredError = _requiredText(value, 'Username');
                  if (requiredError != null) return requiredError;
                  if (!RegExp(
                    r'^[A-Za-z0-9_]{3,30}$',
                  ).hasMatch(value!.trim())) {
                    return 'Use 3–30 letters, numbers, or underscores';
                  }
                  return null;
                },
              ),
              SizedBox(height: 14.h),
              _field(
                controller: _emailController,
                label: 'Email address',
                icon: Icons.email_outlined,
                keyboardType: TextInputType.emailAddress,
                validator: _validateEmail,
              ),
              SizedBox(height: 14.h),
              _field(
                controller: _passwordController,
                label: 'Password',
                icon: Icons.lock_outline,
                obscureText: _obscurePassword,
                validator: _validatePassword,
                suffixIcon: IconButton(
                  onPressed: () =>
                      setState(() => _obscurePassword = !_obscurePassword),
                  icon: Icon(
                    _obscurePassword ? Icons.visibility_off : Icons.visibility,
                  ),
                ),
              ),
              SizedBox(height: 14.h),
              _field(
                controller: _confirmPasswordController,
                label: 'Confirm password',
                icon: Icons.lock_reset,
                obscureText: _obscureConfirmation,
                validator: (value) {
                  if (value != _passwordController.text) {
                    return 'Passwords do not match';
                  }
                  return null;
                },
                suffixIcon: IconButton(
                  onPressed: () => setState(
                    () => _obscureConfirmation = !_obscureConfirmation,
                  ),
                  icon: Icon(
                    _obscureConfirmation
                        ? Icons.visibility_off
                        : Icons.visibility,
                  ),
                ),
              ),
              SizedBox(height: 24.h),
              SizedBox(
                height: 50.h,
                child: ElevatedButton(
                  onPressed: _isLoading ? null : _createAccount,
                  child: _isLoading
                      ? const SizedBox.square(
                          dimension: 22,
                          child: CircularProgressIndicator(strokeWidth: 2.5),
                        )
                      : const Text('Create Account'),
                ),
              ),
              SizedBox(height: 16.h),
            ],
          ),
        ),
      ),
    );
  }

  Widget _field({
    required TextEditingController controller,
    required String label,
    required IconData icon,
    required String? Function(String?) validator,
    TextInputType? keyboardType,
    List<TextInputFormatter>? inputFormatters,
    bool obscureText = false,
    Widget? suffixIcon,
  }) {
    return TextFormField(
      controller: controller,
      keyboardType: keyboardType,
      inputFormatters: inputFormatters,
      obscureText: obscureText,
      validator: validator,
      decoration: InputDecoration(
        labelText: label,
        prefixIcon: Icon(icon),
        suffixIcon: suffixIcon,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12.r)),
      ),
    );
  }
}
