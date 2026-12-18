// lib/home_screen.dart

import 'package:flutter/material.dart';
import 'package:animated_text_kit/animated_text_kit.dart';

// Ganti import ini dengan path file yang sesuai di proyek Anda
import 'package:aplikasi_flutter/screens/note_screen.dart';
import 'package:aplikasi_flutter/screens/project_list_page.dart';

// Warna dasar untuk efek Neumorphism
const Color M_BACKGROUND_COLOR = Color(0xFFF0F0F3);
const Color M_PRIMARY_COLOR = Color(
  0xFF5A95E0,
); // A bright color for selected items
const Color M_SHADOW_COLOR_LIGHT = Color(0xFFFFFFFF);
const Color M_SHADOW_COLOR_DARK = Color(0xFFB8B8BA);

//==================================================================
// WIDGET KUSTOM: Neumorphic Container
//==================================================================
class NeumorphicContainer extends StatelessWidget {
  final Widget child;
  final double width;
  final double height;
  final bool isPressed;

  const NeumorphicContainer({
    Key? key,
    required this.child,
    this.width = 100,
    this.height = 100,
    this.isPressed = false,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: M_BACKGROUND_COLOR,
        borderRadius: BorderRadius.circular(15),
        gradient: isPressed
            ? LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  M_SHADOW_COLOR_DARK.withOpacity(0.5),
                  M_SHADOW_COLOR_LIGHT,
                ],
              )
            : null,
        boxShadow: isPressed
            ? [] // No shadow when pressed
            : [
                const BoxShadow(
                  color: M_SHADOW_COLOR_DARK,
                  offset: Offset(4, 4),
                  blurRadius: 15,
                  spreadRadius: 1,
                ),
                const BoxShadow(
                  color: M_SHADOW_COLOR_LIGHT,
                  offset: Offset(-4, -4),
                  blurRadius: 15,
                  spreadRadius: 1,
                ),
              ],
      ),
      child: child,
    );
  }
}

//==================================================================
// WIDGET UTAMA (HOME SCREEN)
//==================================================================
class HomeScreen extends StatefulWidget {
  const HomeScreen({Key? key}) : super(key: key);

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _selectedIndex = 0;
  bool _isHeaderVisible = false;

  static const List<Widget> _pages = <Widget>[
    Projectlistpage(),
    NotesListScreen(),
  ];

  @override
  void initState() {
    super.initState();
    // Used to trigger the fade-in animation for the header
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        setState(() {
          _isHeaderVisible = true;
        });
      }
    });
  }

  void _onItemTapped(int index) {
    setState(() {
      _selectedIndex = index;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: M_BACKGROUND_COLOR,
      body: LayoutBuilder(
        builder: (context, constraints) {
          if (constraints.maxWidth > 640) {
            return _buildWideLayout();
          } else {
            return _buildNarrowLayout();
          }
        },
      ),
    );
  }

  // Helper widget for the animated header to avoid code repetition
  Widget _buildAnimatedHeader() {
    const headerTextStyle = TextStyle(
      fontSize: 22,
      fontWeight: FontWeight.bold,
      color: Color(0xFF4D4D4D),
    );

    return AnimatedOpacity(
      duration: const Duration(milliseconds: 500),
      opacity: _isHeaderVisible ? 1.0 : 0.0,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 10),
        decoration: const BoxDecoration(
          color: M_BACKGROUND_COLOR,
          boxShadow: [
            BoxShadow(
              color: M_SHADOW_COLOR_DARK,
              offset: Offset(2, 2),
              blurRadius: 10,
            ),
            BoxShadow(
              color: M_SHADOW_COLOR_LIGHT,
              offset: Offset(-2, -2),
              blurRadius: 10,
            ),
          ],
        ),
        child: Align(
          // MODIFIED: This is the only line that changed!
          alignment: Alignment.center,
          child: AnimatedTextKit(
            isRepeatingAnimation: false,
            animatedTexts: [
              TypewriterAnimatedText(
                'Ferbos Survey Tool',
                textStyle: headerTextStyle,
                speed: const Duration(milliseconds: 100),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildWideLayout() {
    return Column(
      children: [
        SizedBox(height: kToolbarHeight + 20, child: _buildAnimatedHeader()),
        Expanded(
          child: Row(
            children: [
              Padding(
                padding: const EdgeInsets.all(20.0),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    _buildNavButton(Icons.list_alt, 'Projects', 0),
                    const SizedBox(height: 30),
                    _buildNavButton(Icons.note_alt, 'Notes', 1),
                  ],
                ),
              ),
              const VerticalDivider(
                thickness: 1,
                width: 1,
                color: M_SHADOW_COLOR_DARK,
              ),
              Expanded(
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 300),
                  transitionBuilder:
                      (Widget child, Animation<double> animation) {
                        return FadeTransition(opacity: animation, child: child);
                      },
                  child: Container(
                    key: ValueKey<int>(_selectedIndex),
                    child: _pages.elementAt(_selectedIndex),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildNarrowLayout() {
    return Column(
      children: [
        Container(
          height: kToolbarHeight + MediaQuery.of(context).padding.top,
          padding: EdgeInsets.only(top: MediaQuery.of(context).padding.top),
          child: _buildAnimatedHeader(),
        ),
        Expanded(
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 300),
            transitionBuilder: (Widget child, Animation<double> animation) {
              return FadeTransition(opacity: animation, child: child);
            },
            child: Container(
              key: ValueKey<int>(_selectedIndex),
              child: _pages.elementAt(_selectedIndex),
            ),
          ),
        ),
        Container(
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: const BoxDecoration(
            color: M_BACKGROUND_COLOR,
            boxShadow: [
              BoxShadow(
                color: M_SHADOW_COLOR_LIGHT,
                offset: Offset(0, -2),
                blurRadius: 5,
              ),
            ],
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              _buildNavButton(Icons.list_alt, 'Projects', 0, isMobile: true),
              _buildNavButton(Icons.note_alt, 'Notes', 1, isMobile: true),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildNavButton(
    IconData icon,
    String label,
    int index, {
    bool isMobile = false,
  }) {
    bool isSelected = _selectedIndex == index;
    return GestureDetector(
      onTap: () => _onItemTapped(index),
      child: NeumorphicContainer(
        width: isMobile ? 120 : 100,
        height: isMobile ? 60 : 100,
        isPressed: isSelected,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              color: isSelected ? M_PRIMARY_COLOR : Colors.grey.shade600,
              size: 28,
            ),
            if (!isMobile) ...[
              const SizedBox(height: 8),
              Text(
                label,
                style: TextStyle(
                  fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                  color: isSelected ? M_PRIMARY_COLOR : Colors.grey.shade600,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
