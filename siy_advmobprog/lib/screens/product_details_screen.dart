import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../models/product.dart';
import '../widgets/custom_text.dart';

class ProductDetailsScreen extends StatelessWidget {
  final Product product;

  const ProductDetailsScreen({super.key, required this.product});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color.fromARGB(255, 236, 236, 237), 
      body: SafeArea(
        child: Column(

          // used the sme picture of the product and back button working only
          children: [
            Expanded(
              flex: 3,
              child: Stack(
                children: [
                  Center(
                    child: Padding(
                      padding: EdgeInsets.all(32.r),
                      child: Image.network(
                        product.thumbnail, 
                        fit: BoxFit.contain,
                        errorBuilder: (_, __, ___) => Icon(Icons.image, size: 64.sp),
                      ),
                    ),
                  ),
                  Positioned(
                    top: 16.h,
                    left: 16.w,
                    child: IconButton(
                      icon: const Icon(Icons.arrow_back_ios, color: Colors.black54),
                      onPressed: () => Navigator.pop(context),
                    ),
                  ),
                  Positioned(
                    top: 16.h,
                    right: 16.w,
                    child: IconButton(
                      icon: const Icon(Icons.menu, color: Colors.black54),
                      onPressed: () {},
                    ),
                  ),
                ],
              ),
            ),
            
            // bottom section where the details of the product are shown
            Expanded(
              flex: 4,
              child: Container(
                width: double.infinity,
                decoration: BoxDecoration(
                  color: Theme.of(context).scaffoldBackgroundColor,
                  borderRadius: BorderRadius.only(
                    topLeft: Radius.circular(32.r),
                    topRight: Radius.circular(32.r),
                  ),
                ),
                child: Padding(
                  padding: EdgeInsets.symmetric(horizontal: 24.w, vertical: 32.h),
                  child: SingleChildScrollView(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Center(
                          child: ElevatedButton(
                            onPressed: () {},
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.white,
                              foregroundColor: Colors.black,
                              elevation: 2,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(24.r),
                              ),
                              padding: EdgeInsets.symmetric(horizontal: 32.w, vertical: 12.h),
                            ),
                            child: CustomText(
                              text: 'Read All',
                              fontSize: 14.sp,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        SizedBox(height: 32.h),
                        CustomText(
                          text: product.title,
                          fontSize: 24.sp,
                          fontWeight: FontWeight.bold,
                        ),
                        SizedBox(height: 8.h),
                        CustomText(
                          text: '\$${product.price.toStringAsFixed(2)}',
                          fontSize: 20.sp,
                          fontWeight: FontWeight.w600,
                          // color: Colors.indigo,
                        ),
                        SizedBox(height: 16.h),
                        CustomText(
                          text: product.description,
                          fontSize: 16.sp,
                          // color: Colors.grey.shade600,
                        ),
                        SizedBox(height: 24.h),
                        Row(
                          children: [
                            Icon(Icons.star, color: Colors.amber, size: 20.sp),
                            SizedBox(width: 8.w),
                            CustomText(
                              text: product.rating.toString(),
                              fontSize: 16.sp,
                              fontWeight: FontWeight.bold,
                            ),
                            SizedBox(width: 24.w),
                            Icon(Icons.inventory, color: Colors.grey, size: 20.sp),
                            SizedBox(width: 8.w),
                            CustomText(
                              text: 'In Stock: ${product.stock}',
                              fontSize: 16.sp,
                            ),
                          ],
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
}
