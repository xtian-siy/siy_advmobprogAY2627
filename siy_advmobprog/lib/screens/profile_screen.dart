import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../widgets/custom_text.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          CircleAvatar(
            radius: 38.r,
            child: Icon(Icons.person, size: 40.sp),
          ),
          SizedBox(height: 12.h),
          CustomText(
            text: 'Profile',
            fontSize: 20.sp,
            fontWeight: FontWeight.bold,
          ),
        ],
      ),
    );
  }
}
