import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../constants.dart';
import '../models/cart.dart';
import '../services/cart_service.dart';
import '../services/product_service.dart';
import '../services/user_service.dart';
import '../widgets/custom_text.dart';
import 'details_screen.dart';

class CartScreen extends StatefulWidget {
  const CartScreen({super.key});

  @override
  State<CartScreen> createState() => _CartScreenState();
}

class _CartScreenState extends State<CartScreen> {
  late Future<Cart?> _cartFuture;

  // this stores the current quantity of each product
  final Map<int, int> _quantities = {};

  @override
  void initState() {
    super.initState();
    _cartFuture = _fetchUserCart();
  }

  // This method fetches the cart for the currently authenticated user.
  Future<Cart?> _fetchUserCart() async {
    final userId = await UserService().getSavedUserId() ?? cartUserId;
    return await CartService().getCartByUserId(userId);
  }

  Future<void> _refreshCart() async {
    setState(() {
      _quantities.clear();
      _cartFuture = _fetchUserCart();
    });

    await _cartFuture;
  }

  int _getQuantity(CartProduct item) {
    return _quantities[item.id] ?? item.quantity;
  }

  void _increaseQuantity(CartProduct item) {
    setState(() {
      final currentQuantity = _getQuantity(item);
      _quantities[item.id] = currentQuantity + 1;
    });
  }

  void _decreaseQuantity(CartProduct item) {
    setState(() {
      final currentQuantity = _getQuantity(item);

      if (currentQuantity > 1) {
        _quantities[item.id] = currentQuantity - 1;
      }
    });
  }


  double _calculateSubtotal(Cart cart) {
    double subtotal = 0;

    for (final item in cart.products) {
      final quantity = _getQuantity(item);

      subtotal += item.price * quantity;
    }

    return subtotal;
  }

  double _calculateDiscount(Cart cart) {
    double discount = 0;

    for (final item in cart.products) {
      final quantity = _getQuantity(item);

      final itemSubtotal = item.price * quantity;

      final itemDiscount = itemSubtotal * (item.discountPercentage / 100);

      discount += itemDiscount;
    }

    return discount;
  }

  double _calculateTotal(Cart cart) {
    final subtotal = _calculateSubtotal(cart);
    final discount = _calculateDiscount(cart);

    return subtotal - discount;
  }

  double _calculateItemTotal(CartProduct item) {
    final quantity = _getQuantity(item);

    return item.price * quantity;
  }

  double _calculateItemDiscountedTotal(CartProduct item) {
    final itemTotal = _calculateItemTotal(item);

    return itemTotal - (itemTotal * (item.discountPercentage / 100));
  }

// clicks and renders product detail screen
  Future<void> _openProductDetails(CartProduct cartProduct) async {
    try {
      final product = await ProductService().getProductById(cartProduct.id);

      if (!mounted) return;
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => ProductDetailsScreen(product: product),
        ),
      );
    } catch (error) {
      if (!mounted) return;

      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Unable to open product: $error')));
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Cart?>(
      future: _cartFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }

        if (snapshot.hasError) {
          return RefreshIndicator(
            onRefresh: _refreshCart,
            child: ListView(
              children: [
                SizedBox(height: 220.h),
                Center(
                  child: Padding(
                    padding: EdgeInsets.all(24.r),
                    child: CustomText(
                      text: 'Error loading cart:\n${snapshot.error}',
                      fontSize: 14.sp,
                      textAlign: TextAlign.center,
                    ),
                  ),
                ),
              ],
            ),
          );
        }

        final cart = snapshot.data;

        if (cart == null || cart.products.isEmpty) {
          return RefreshIndicator(
            onRefresh: _refreshCart,
            child: ListView(
              children: [
                SizedBox(height: 220.h),
                Center(
                  child: CustomText(
                    text: 'Your cart is empty.',
                    fontSize: 16.sp,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          );
        }

        // calculates the total
        final subtotal = _calculateSubtotal(cart);
        final discount = _calculateDiscount(cart);
        final finalTotal = _calculateTotal(cart);

        return RefreshIndicator(
          onRefresh: _refreshCart,
          child: ListView(
            padding: EdgeInsets.fromLTRB(16.w, 12.h, 16.w, 24.h),
            children: [
              ...cart.products.map((item) {
                final quantity = _getQuantity(item);

                final itemTotal = _calculateItemTotal(item);

                final itemDiscountedTotal = _calculateItemDiscountedTotal(item);

                // used inkwell too just like in the product_screen
                return Padding(
                  padding: EdgeInsets.only(bottom: 10.h),
                  child: InkWell(
                    onTap: () => _openProductDetails(item),
                    borderRadius: BorderRadius.circular(14.r),

                    child: Card(
                      elevation: 1,
                      margin: EdgeInsets.zero,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14.r),
                      ),
                      child: Padding(
                        padding: EdgeInsets.all(10.r),
                        child: Row(
                          children: [
                            ClipRRect(
                              borderRadius: BorderRadius.circular(10.r),
                              child: Image.network(
                                item.thumbnail,
                                width: 72.w,
                                height: 72.w,
                                fit: BoxFit.cover,
                                errorBuilder: (_, __, ___) {
                                  return Container(
                                    width: 72.w,
                                    height: 72.w,
                                    color: Theme.of(
                                      context,
                                    ).colorScheme.surfaceContainerHighest,
                                    child: Icon(Icons.image, size: 28.sp),
                                  );
                                },
                              ),
                            ),

                            SizedBox(width: 12.w),

                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  CustomText(
                                    text: item.title,
                                    fontSize: 14.sp,
                                    fontWeight: FontWeight.bold,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                  ),

                                  SizedBox(height: 5.h),

                                  CustomText(
                                    text: '\$${item.price.toStringAsFixed(2)}',
                                    fontSize: 13.sp,
                                    fontWeight: FontWeight.w600,
                                  ),

                                  SizedBox(height: 3.h),

                                  CustomText(
                                    text:
                                        '$quantity × \$${item.price.toStringAsFixed(2)} = \$${itemTotal.toStringAsFixed(2)}',
                                    fontSize: 10.sp,
                                  ),

                                  SizedBox(height: 3.h),

                                  // Discounted total
                                  CustomText(
                                    text:
                                        '${item.discountPercentage.toStringAsFixed(0)}% off • \$${itemDiscountedTotal.toStringAsFixed(2)} total',
                                    fontSize: 10.sp,
                                  ),
                                ],
                              ),
                            ),

                            SizedBox(width: 8.w),

                            Column(
                              children: [
                                GestureDetector(
                                  onTap: () {
                                    _increaseQuantity(item);
                                  },
                                  child: Container(
                                    width: 34.w,
                                    height: 34.w,
                                    decoration: BoxDecoration(
                                      color: Colors.amber,
                                      borderRadius: BorderRadius.circular(9.r),
                                    ),
                                    child: const Icon(Icons.add),
                                  ),
                                ),

                                SizedBox(height: 4.h),

                                CustomText(
                                  text: quantity.toString(),
                                  fontSize: 13.sp,
                                  fontWeight: FontWeight.bold,
                                ),

                                SizedBox(height: 4.h),

                                GestureDetector(
                                  onTap: () {
                                    _decreaseQuantity(item);
                                  },
                                  child: Container(
                                    width: 34.w,
                                    height: 34.w,
                                    decoration: BoxDecoration(
                                      color: Theme.of(
                                        context,
                                      ).colorScheme.surfaceContainerHighest,
                                      borderRadius: BorderRadius.circular(9.r),
                                    ),
                                    child: const Icon(Icons.remove),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              }),

              SizedBox(height: 10.h),

              const Divider(),

              SizedBox(height: 8.h),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  CustomText(text: 'Items', fontSize: 14.sp),
                  CustomText(
                    text: cart.products
                        .fold<int>(0, (sum, item) => sum + _getQuantity(item))
                        .toString(),
                    fontSize: 14.sp,
                    fontWeight: FontWeight.bold,
                  ),
                ],
              ),

              SizedBox(height: 8.h),

              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  CustomText(text: 'Subtotal', fontSize: 14.sp),
                  CustomText(
                    text: '\$${subtotal.toStringAsFixed(2)}',
                    fontSize: 14.sp,
                    fontWeight: FontWeight.bold,
                  ),
                ],
              ),

              SizedBox(height: 8.h),

              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  CustomText(text: 'Discount', fontSize: 14.sp),
                  CustomText(
                    text: '-\$${discount.toStringAsFixed(2)}',
                    fontSize: 14.sp,
                    fontWeight: FontWeight.bold,
                  ),
                ],
              ),

              SizedBox(height: 8.h),

              const Divider(),

              SizedBox(height: 8.h),

              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  CustomText(
                    text: 'Total',
                    fontSize: 18.sp,
                    fontWeight: FontWeight.bold,
                  ),
                  CustomText(
                    text: '\$${finalTotal.toStringAsFixed(2)}',
                    fontSize: 18.sp,
                    fontWeight: FontWeight.bold,
                  ),
                ],
              ),

              SizedBox(height: 18.h),

              // SizedBox(
              //   width: double.infinity,
              //   height: 50.h,
              //   child: ElevatedButton(
              //     onPressed: () {
              //       ScaffoldMessenger.of(context).showSnackBar(
              //         const SnackBar(
              //           content: Text(
              //             'Order confirmation is ready to implement.',
              //           ),
              //         ),
              //       );
              //     },
              //     child: const Text('Confirm Order'),
              //   ),
              // ),
            ],
          ),
        );
      },
    );
  }
}
