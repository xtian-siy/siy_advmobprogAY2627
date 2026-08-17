import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

//screens
import 'cart_screen.dart';
import 'product_screen.dart';
import 'profile_screen.dart';

import '../widgets/custom_text.dart';

class HomeScreen extends StatefulWidget {
  final String username;

  const HomeScreen({super.key, this.username = ''});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _selectedIndex = 0;

  final PageController _pageController = PageController();

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      child: Scaffold(
        appBar: AppBar(
          automaticallyImplyLeading: false,
          elevation: 2,

          title: (_selectedIndex == 0)
              ? Image.asset('assets/images/nubdexchange_logo.png', scale: 11.sp)
              : CustomText(
                  text: _selectedIndex == 1
                      ? 'Cart'
                      : _selectedIndex == 2
                      ? 'Profile'
                      : 'Home',
                  fontSize: 20.sp,
                  fontWeight: FontWeight.w600,
                ),

          actions: [
            IconButton(
              icon: Icon(Icons.settings, size: 24.sp),
              onPressed: () {
                Navigator.pushNamed(context, '/settings');
              },
            ),
          ],
        ),

        // floating action button to the left
        floatingActionButton: _selectedIndex == 1
            ? null
            : FloatingActionButton(
                heroTag: 'chatFab',
                onPressed: _openChat,
                tooltip: 'Chat',
                child: Icon(Icons.chat, size: 22.sp),
              ),

        //Chat button on the bottom-left.
        floatingActionButtonLocation: FloatingActionButtonLocation.startFloat,

        body: PageView(
          physics: const NeverScrollableScrollPhysics(),
          controller: _pageController,

          children: const [ProductScreen(), CartScreen(), ProfileScreen()],

          onPageChanged: (page) {
            setState(() {
              _selectedIndex = page;
            });
          },
        ),

        bottomNavigationBar: SafeArea(
          top: false,
          child: Container(
            height: 68.h,
            decoration: BoxDecoration(
              color:
                  Theme.of(context).bottomAppBarTheme.color ??
                  Theme.of(context).colorScheme.surface,
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.08),
                  blurRadius: 5,
                  offset: const Offset(0, -2),
                ),
              ],
            ),

            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(
                  child: _navItem(icon: Icons.shop_2, label: 'Shop', index: 0),
                ),

                Expanded(
                  child: _navItem(
                    icon: Icons.shopping_cart,
                    label: 'Cart',
                    index: 1,
                  ),
                ),

                Expanded(
                  child: _navItem(
                    icon: Icons.person,
                    label: 'Profile',
                    index: 2,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _navItem({
    required IconData icon,
    required String label,
    required int index,
  }) {
    final bool selected = _selectedIndex == index;

    return InkWell(
      onTap: () {
        _onTappedBar(index);
      },

      child: SizedBox(
        height: 68.h,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,

          children: [
            Icon(
              icon,
              size: 23.sp,
              color: selected
                  ? Theme.of(context).colorScheme.primary
                  : Theme.of(context).iconTheme.color,
            ),

            SizedBox(height: 2.h),

            CustomText(
              text: label,
              fontSize: 10.sp,
              fontWeight: selected ? FontWeight.w600 : FontWeight.normal,
            ),
          ],
        ),
      ),
    );
  }

  void _onTappedBar(int value) {
    setState(() {
      _selectedIndex = value;
    });
    _pageController.jumpToPage(value);
  }

  void _openChat() {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('Chat opened.')));
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }
}
