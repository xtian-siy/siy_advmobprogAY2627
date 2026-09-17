import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../models/login_type.dart';
import '../models/user.dart';
import '../services/user_service.dart';
import '../widgets/custom_text.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final UserService _userService = UserService();
  late Future<_ProfileData> _userFuture;
  bool _isActionRunning = false;

  @override
  void initState() {
    super.initState();
    _userFuture = _fetchUser();
  }



  Future<_ProfileData> _fetchUser() async {  
    //from UserService now chooses Firebase or DummyJSON based on the saved login type
    final loginType = await _userService.getLoginType();
    final userData = await _userService.getUserData();
    return _ProfileData(user: User.fromJson(userData), loginType: loginType);
  }

  Future<void> _loadUserProfile() async {
    final future = _fetchUser();
    setState(() => _userFuture = future);
    await future;
  }

  //clears the selected provider's session/tokens and removesthe complete navigation stack before returning to the login screen
  Future<void> _handleLogout() async {
    final confirmed = await _confirm(
      title: 'Log out?',
      message:
          'Your current session and saved authentication tokens will be cleared.',
      actionLabel: 'Log Out',
    );
    if (!confirmed) return;

    try {
      await _userService.signOut();
      if (!mounted) return;
      Navigator.pushNamedAndRemoveUntil(context, '/signin', (route) => false);
    } catch (error) {
      _showMessage(error.toString(), isError: true);
    }
  }

  //updating of username
  Future<void> _handleUpdateUsername(String currentUsername) async {
    final username = await showDialog<String>(
      context: context,
      builder: (_) => _UpdateUsernameDialog(initialUsername: currentUsername),
    );
    if (username == null || username == currentUsername) return;

    await _runAction(
      () => _userService.updateUsername(username: username),
      successMessage: 'Username updated.',
    );
  }

  //requests the current password so Firebase can -
  // reauthenticate before changing a sensitive credential
  Future<void> _handleChangePassword() async {
    final change = await showDialog<_PasswordChange>(
      context: context,
      builder: (_) => const _ChangePasswordDialog(),
    );
    if (change == null) return;

    await _runAction(
      () => _userService.resetPasswordFromCurrentPassword(
        currentPassword: change.currentPassword,
        newPassword: change.newPassword,
      ),
      successMessage: 'Password changed successfully.',
    );
  }

  // firebase deletion is permanent after reauthentication;
  // DummyJSON deletion is clearly presented as a simulated operation.
  Future<void> _handleDeleteAccount(LoginType loginType) async {
    final password = await showDialog<String>(
      context: context,
      builder: (_) => _DeleteAccountDialog(loginType: loginType),
    );
    if (password == null) return;

    setState(() => _isActionRunning = true);
    try {
      await _userService.deleteAccount(password: password);
      if (!mounted) return;
      Navigator.pushNamedAndRemoveUntil(context, '/signin', (route) => false);
    } catch (error) {
      if (!mounted) return;
      setState(() => _isActionRunning = false);
      _showMessage(error.toString(), isError: true);
    }
  }

  Future<void> _runAction(
    Future<void> Function() action, {
    required String successMessage,
  }) async {
    setState(() => _isActionRunning = true);
    try {
      await action();
      if (!mounted) return;
      await _loadUserProfile();
      if (!mounted) return;
      _showMessage(successMessage);
    } catch (error) {
      if (!mounted) return;
      _showMessage(error.toString(), isError: true);
    } finally {
      if (mounted) setState(() => _isActionRunning = false);
    }
  }

  Future<bool> _confirm({
    required String title,
    required String message,
    required String actionLabel,
  }) async {
    return await showDialog<bool>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            title: Text(title),
            content: Text(message),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext, false),
                child: const Text('Cancel'),
              ),
              ElevatedButton(
                onPressed: () => Navigator.pop(dialogContext, true),
                child: Text(actionLabel),
              ),
            ],
          ),
        ) ??
        false;
  }

  void _showMessage(String message, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError ? Theme.of(context).colorScheme.error : null,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<_ProfileData>(
      future: _userFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) {
          return _ProfileError(
            message: snapshot.error.toString(),
            onRetry: _loadUserProfile,
          );
        }

        final profile = snapshot.data;
        if (profile == null) {
          return const Center(child: Text('No user data available.'));
        }
        final user = profile.user;

        return RefreshIndicator(
          onRefresh: _loadUserProfile,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: EdgeInsets.symmetric(horizontal: 20.w, vertical: 20.h),
            children: [
              Center(
                child: CircleAvatar(
                  radius: 52.r,
                  backgroundColor: Theme.of(
                    context,
                  ).colorScheme.primaryContainer,
                  backgroundImage: user.image.isEmpty
                      ? null
                      : NetworkImage(user.image),
                  child: user.image.isEmpty
                      ? Icon(Icons.person, size: 50.sp)
                      : null,
                ),
              ),
              SizedBox(height: 12.h),
              Center(
                child: CustomText(
                  text: user.fullName.isNotEmpty
                      ? user.fullName
                      : user.username,
                  fontSize: 21.sp,
                  fontWeight: FontWeight.bold,
                ),
              ),
              SizedBox(height: 4.h),
              Center(child: Text('@${user.username}')),
              SizedBox(height: 8.h),
              Center(
                child: Chip(
                  avatar: Icon(
                    profile.loginType == LoginType.firebase
                        ? Icons.local_fire_department
                        : Icons.data_object,
                    size: 18.sp,
                  ),
                  label: Text('${profile.loginType.label} account'),
                ),
              ),
              SizedBox(height: 20.h),
              _buildInfoCard(
                title: 'Account Information',
                items: [
                  _InfoItem(Icons.email_outlined, 'Email', user.email),
                  if (user.age > 0)
                    _InfoItem(Icons.cake_outlined, 'Age', '${user.age}'),
                  if (user.phone.isNotEmpty)
                    _InfoItem(Icons.phone_outlined, 'Contact', user.phone),
                  if (user.gender.isNotEmpty)
                    _InfoItem(Icons.person_outline, 'Gender', user.gender),
                  _InfoItem(
                    Icons.badge_outlined,
                    profile.loginType == LoginType.firebase
                        ? 'Firebase UID'
                        : 'DummyJSON User ID',
                    profile.loginType == LoginType.firebase
                        ? user.uid
                        : '${user.id}',
                  ),
                ],
              ),
              SizedBox(height: 16.h),
              Card(
                child: Column(
                  children: [
                    ListTile(
                      leading: const Icon(Icons.edit_outlined),
                      title: const Text('Update username'),
                      trailing: const Icon(Icons.chevron_right),
                      enabled: !_isActionRunning,
                      onTap: () => _handleUpdateUsername(user.username),
                    ),
                    const Divider(height: 1),
                    ListTile(
                      leading: const Icon(Icons.password_outlined),
                      title: const Text('Change password'),
                      subtitle: profile.loginType == LoginType.dummyJson
                          ? const Text('Simulated by DummyJSON')
                          : const Text('Requires your current password'),
                      trailing: const Icon(Icons.chevron_right),
                      enabled: !_isActionRunning,
                      onTap: _handleChangePassword,
                    ),
                    const Divider(height: 1),
                    ListTile(
                      leading: Icon(
                        Icons.delete_outline,
                        color: Theme.of(context).colorScheme.error,
                      ),
                      title: Text(
                        'Delete account',
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                      trailing: const Icon(Icons.chevron_right),
                      enabled: !_isActionRunning,
                      onTap: () => _handleDeleteAccount(profile.loginType),
                    ),
                  ],
                ),
              ),
              if (_isActionRunning) ...[
                SizedBox(height: 16.h),
                const Center(child: CircularProgressIndicator()),
              ],
              SizedBox(height: 20.h),
              OutlinedButton.icon(
                onPressed: _isActionRunning ? null : _handleLogout,
                icon: const Icon(Icons.logout),
                label: const Text('Log Out'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: Theme.of(context).colorScheme.error,
                ),
              ),
              SizedBox(height: 20.h),
            ],
          ),
        );
      },
    );
  }

  Widget _buildInfoCard({
    required String title,
    required List<_InfoItem> items,
  }) {
    return Card(
      child: Padding(
        padding: EdgeInsets.all(16.r),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            CustomText(
              text: title,
              fontSize: 15.sp,
              fontWeight: FontWeight.bold,
            ),
            SizedBox(height: 12.h),
            for (final item in items)
              Padding(
                padding: EdgeInsets.only(bottom: 12.h),
                child: Row(
                  children: [
                    Icon(
                      item.icon,
                      color: Theme.of(context).colorScheme.primary,
                    ),
                    SizedBox(width: 12.w),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            item.label,
                            style: Theme.of(context).textTheme.labelSmall,
                          ),
                          SelectableText(item.value),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

// owns its controller for the full dialog route lifecycle,
//this prevents the controller from being disposed while Flutter is still removing the route
class _UpdateUsernameDialog extends StatefulWidget {
  const _UpdateUsernameDialog({required this.initialUsername});

  final String initialUsername;

  @override
  State<_UpdateUsernameDialog> createState() => _UpdateUsernameDialogState();
}

class _UpdateUsernameDialogState extends State<_UpdateUsernameDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialUsername);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Update username'),
      content: Form(
        key: _formKey,
        child: TextFormField(
          controller: _controller,
          autofocus: true,
          textInputAction: TextInputAction.done,
          decoration: const InputDecoration(
            labelText: 'Username',
            prefixIcon: Icon(Icons.alternate_email),
          ),
          validator: (value) {
            final username = value?.trim() ?? '';
            if (!RegExp(r'^[A-Za-z0-9_]{3,30}$').hasMatch(username)) {
              return 'Use 3-30 letters, numbers, or underscores';
            }
            return null;
          },
          onFieldSubmitted: (_) => _submit(),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        ElevatedButton(onPressed: _submit, child: const Text('Save')),
      ],
    );
  }

  void _submit() {
    if (_formKey.currentState?.validate() ?? false) {
      Navigator.pop(context, _controller.text.trim());
    }
  }
}

// owns its controller for the full dialog route lifecycle,
// this prevents the controller from being disposed while Flutter is still removing the route
class _ChangePasswordDialog extends StatefulWidget {
  const _ChangePasswordDialog();

  @override
  State<_ChangePasswordDialog> createState() => _ChangePasswordDialogState();
}

class _ChangePasswordDialogState extends State<_ChangePasswordDialog> {
  final _formKey = GlobalKey<FormState>();
  final _currentController = TextEditingController();
  final _newController = TextEditingController();
  final _confirmController = TextEditingController();

  bool _hideCurrentPassword = true;
  bool _hideNewPassword = true;
  bool _hideConfirmation = true;

  @override
  void dispose() {
    _currentController.dispose();
    _newController.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Change password'),
      content: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: _currentController,
                obscureText: _hideCurrentPassword,
                textInputAction: TextInputAction.next,
                decoration: InputDecoration(
                  labelText: 'Current password',
                  suffixIcon: _visibilityButton(
                    hidden: _hideCurrentPassword,
                    onPressed: () => setState(
                      () => _hideCurrentPassword = !_hideCurrentPassword,
                    ),
                  ),
                ),
                validator: (value) => value == null || value.isEmpty
                    ? 'Enter your current password'
                    : null,
              ),
              SizedBox(height: 12.h),
              TextFormField(
                controller: _newController,
                obscureText: _hideNewPassword,
                textInputAction: TextInputAction.next,
                decoration: InputDecoration(
                  labelText: 'New password',
                  suffixIcon: _visibilityButton(
                    hidden: _hideNewPassword,
                    onPressed: () =>
                        setState(() => _hideNewPassword = !_hideNewPassword),
                  ),
                ),
                validator: _validateNewPassword,
              ),
              SizedBox(height: 12.h),
              TextFormField(
                controller: _confirmController,
                obscureText: _hideConfirmation,
                textInputAction: TextInputAction.done,
                decoration: InputDecoration(
                  labelText: 'Confirm new password',
                  suffixIcon: _visibilityButton(
                    hidden: _hideConfirmation,
                    onPressed: () =>
                        setState(() => _hideConfirmation = !_hideConfirmation),
                  ),
                ),
                validator: (value) => value != _newController.text
                    ? 'Passwords do not match'
                    : null,
                onFieldSubmitted: (_) => _submit(),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        ElevatedButton(onPressed: _submit, child: const Text('Change')),
      ],
    );
  }

  Widget _visibilityButton({
    required bool hidden,
    required VoidCallback onPressed,
  }) {
    return IconButton(
      tooltip: hidden ? 'Show password' : 'Hide password',
      onPressed: onPressed,
      icon: Icon(hidden ? Icons.visibility_off : Icons.visibility),
    );
  }

  String? _validateNewPassword(String? value) {
    if (value == null || value.length < 8) {
      return 'Use at least 8 characters';
    }
    if (!RegExp(r'[A-Za-z]').hasMatch(value) ||
        !RegExp(r'[0-9]').hasMatch(value)) {
      return 'Include at least one letter and one number';
    }
    return null;
  }

  void _submit() {
    if (_formKey.currentState?.validate() ?? false) {
      Navigator.pop(
        context,
        _PasswordChange(
          currentPassword: _currentController.text,
          newPassword: _newController.text,
        ),
      );
    }
  }
}

class _DeleteAccountDialog extends StatefulWidget {
  const _DeleteAccountDialog({required this.loginType});

  final LoginType loginType;

  @override
  State<_DeleteAccountDialog> createState() => _DeleteAccountDialogState();
}

class _DeleteAccountDialogState extends State<_DeleteAccountDialog> {
  final _formKey = GlobalKey<FormState>();
  final _controller = TextEditingController();
  bool _hidePassword = true;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Delete account?'),
      content: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              widget.loginType == LoginType.firebase
                  ? 'This permanently deletes your Firebase Auth account. Enter your current password to continue.'
                  : 'DummyJSON will only simulate deletion. Enter the demo account password to continue.',
            ),
            SizedBox(height: 12.h),
            TextFormField(
              controller: _controller,
              obscureText: _hidePassword,
              textInputAction: TextInputAction.done,
              decoration: InputDecoration(
                labelText: 'Current password',
                suffixIcon: IconButton(
                  tooltip: _hidePassword ? 'Show password' : 'Hide password',
                  onPressed: () =>
                      setState(() => _hidePassword = !_hidePassword),
                  icon: Icon(
                    _hidePassword ? Icons.visibility_off : Icons.visibility,
                  ),
                ),
              ),
              validator: (value) => value == null || value.isEmpty
                  ? 'Current password is required'
                  : null,
              onFieldSubmitted: (_) => _submit(),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: Theme.of(context).colorScheme.error,
            foregroundColor: Theme.of(context).colorScheme.onError,
          ),
          onPressed: _submit,
          child: const Text('Delete'),
        ),
      ],
    );
  }

  void _submit() {
    if (_formKey.currentState?.validate() ?? false) {
      Navigator.pop(context, _controller.text);
    }
  }
}

class _ProfileError extends StatelessWidget {
  const _ProfileError({required this.message, required this.onRetry});

  final String message;
  final Future<void> Function() onRetry;

  @override
  Widget build(BuildContext context) {
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      children: [
        SizedBox(height: 180.h),
        Icon(
          Icons.error_outline,
          size: 48.sp,
          color: Theme.of(context).colorScheme.error,
        ),
        SizedBox(height: 12.h),
        Text('Unable to load profile:\n$message', textAlign: TextAlign.center),
        SizedBox(height: 12.h),
        Center(
          child: ElevatedButton.icon(
            onPressed: onRetry,
            icon: const Icon(Icons.refresh),
            label: const Text('Retry'),
          ),
        ),
      ],
    );
  }
}

class _ProfileData {
  const _ProfileData({required this.user, required this.loginType});

  final User user;
  final LoginType loginType;
}

class _PasswordChange {
  const _PasswordChange({
    required this.currentPassword,
    required this.newPassword,
  });

  final String currentPassword;
  final String newPassword;
}

class _InfoItem {
  const _InfoItem(this.icon, this.label, this.value);

  final IconData icon;
  final String label;
  final String value;
}
