import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import '../services/user_service.dart';
import '../widgets/custom_text.dart';

// checks about the user has an existing authenticated session
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  final UserService _userService = UserService();

  @override
  void initState() {
    super.initState();
    _checkAuthentication();
  }

  //Determines if user is already logged in on app startup process
  Future<void> _checkAuthentication() async {
    await Future.delayed(const Duration(milliseconds: 1500));

    if (!mounted) return;

    final loggedIn = await _userService.isLoggedIn();

    if (!mounted) return;

    if (loggedIn) {
      Navigator.pushReplacementNamed(context, '/home');
    } else {
      Navigator.pushReplacementNamed(context, '/signin');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: 24.w),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Image.asset(
                'assets/images/nubdexchange_logo.png',
                width: 220.w,
                errorBuilder: (context, error, stackTrace) {
                  return CustomText(
                    text: 'NUBD Exchange',
                    fontSize: 28.sp,
                    fontWeight: FontWeight.bold,
                  );
                },
              ),
              SizedBox(height: 32.h),
              SizedBox( 
                width: 28.w,
                height: 28.w,
                child: const CircularProgressIndicator(strokeWidth: 2.5),// Loading indicator while checking session
              ),
              SizedBox(height: 16.h),
              CustomText(
                text: 'Loading...',
                fontSize: 14.sp,
                fontWeight: FontWeight.w500,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

