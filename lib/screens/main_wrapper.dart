import 'package:flutter/material.dart';
import 'package:bookmyturf/widgets/liquid_nav_bar.dart';
import 'package:bookmyturf/widgets/liquid_nav_item.dart';
import 'package:bookmyturf/screens/home/home_screen.dart';
import 'package:bookmyturf/screens/booking/booking_history_screen.dart';
import 'Profile/profile_screen.dart';
import 'like_screen.dart';

class MainWrapper extends StatefulWidget {
  const MainWrapper({super.key});

  @override
  State<MainWrapper> createState() => _MainWrapperState();
}

class _MainWrapperState extends State<MainWrapper> {
  int _currentIndex = 0;

  final List<Widget> _pages = const [
    HomeScreen(),
    // CalendarScreen(),
    BookingHistoryScreen(),
    LikeScreen(),
    ProfileScreen(),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      extendBody: true,
      body: Stack(
        children: [
          // Shows only 1 child at a time (keeps state alive)
          IndexedStack(index: _currentIndex, children: _pages),

          // Floating nav bar always on top
          LiquidNavBar(
            items: const [
              LiquidNavItem(icon: Icons.home_rounded, label: 'Home'),
              LiquidNavItem(
                icon: Icons.calendar_month_rounded,
                label: 'Bookings',
              ),
              LiquidNavItem(icon: Icons.favorite_rounded, label: 'Saved'),
              LiquidNavItem(icon: Icons.person_rounded, label: 'Profile'),
            ],
            selectedIndex: _currentIndex,
            onChanged: (index) {
              setState(() => _currentIndex = index);
            },
          ),
        ],
      ),
    );
  }
}
