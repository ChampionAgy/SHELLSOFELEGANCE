import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:smart_elegant/MyTheme/themes.dart';
import 'package:smart_elegant/fragments/colors_fragment.dart';
import 'package:smart_elegant/fragments/profile_fragment.dart';
import 'package:smart_elegant/fragments/search_fragment.dart';

import '../fragments/home_fragment.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => HomePageState();
}

class HomePageState extends State<HomePage> {
  int _currentIndex = 0;

  late AssetImage bgImage;

  @override
  void initState() {
    super.initState();
    bgImage = const AssetImage('assets/main_bg.jpg');
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // 2. This warms up the cache and loads the image into memory early
    precacheImage(bgImage, context);
  }

  final List<Widget> _fragments = [
    const HomeFragment(),
    const SearchFragment(),
    const ColorsFragment(),
    const ProfileFragment(),
  ];

  // Optional: Dynamic titles for the AppBar depending on which tab is active
  final List<String> _titles = [
    'Welcome',
    'Explore',
    'Notifications',
    'My Profile'
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF121212),

      // IndexedStack retains the active state and memory of all tabs concurrently
      body: IndexedStack(
        index: _currentIndex,
        children: _fragments,
      ),

      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          border: Border(
              top: BorderSide(color: Colors.white.withOpacity(0.05), width: 1)),
        ),
        child: BottomNavigationBar(
          currentIndex: _currentIndex,
          onTap: (int index) {
            setState(() {
              _currentIndex = index;
            });
          },
          backgroundColor: const Color(0xFF1A1A22),
          selectedItemColor: MyColors.mainGreen,
          unselectedItemColor: Colors.white38,
          selectedFontSize: 12,
          unselectedFontSize: 12,
          type: BottomNavigationBarType.fixed,
          items: const [
            BottomNavigationBarItem(
              icon: Padding(padding: EdgeInsets.only(bottom: 4),
                  child: Icon(Icons.bluetooth_connected)),
              label: 'Bluetooth',
            ),
            BottomNavigationBarItem(
              icon: Padding(padding: EdgeInsets.only(bottom: 4),
                  child: Icon(Icons.search_rounded)),
              label: 'Search',
            ),
            BottomNavigationBarItem(
              icon: Padding(padding: EdgeInsets.only(bottom: 4),
                  child: Icon(Icons.color_lens)),
              label: 'Colors',
            ),
            BottomNavigationBarItem(
              icon: Padding(padding: EdgeInsets.only(bottom: 4),
                  child: Icon(Icons.bolt_rounded)),
              label: 'Alerts',
            ),
          ],
        ),

      ),
    );

    // floatingActionButton: Padding(
    //   padding: const EdgeInsets.symmetric(horizontal: 16.0), // Adds side breathing room
    //   child: SizedBox(
    //     width: double.infinity, // Forces the button to stretch horizontally
    //     height: 55,            // Generous height for a great tap target
    //     child: FloatingActionButton.extended(
    //       onPressed: () {
    //         // Handle your action here
    //       },
    //       backgroundColor: MyColors.mainGreen, // Change to match your brand colors
    //       elevation: 4,                      // Adds a subtle shadow above the navbar
    //       label: const Text(
    //         'Search Devices',
    //         style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold),
    //       ),
    //     ),
    //   ),
    // ),
    //
    // // 2. Center the extended button across the bottom of the screen
    // floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
  }
}

// 'package:smart_elegant/fragments