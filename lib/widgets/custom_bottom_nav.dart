import 'package:flutter/material.dart';
import 'package:prima_app/screens/home_page.dart';
import 'package:prima_app/screens/profile_page.dart';
import 'package:prima_app/screens/lista_utenti_page.dart';

class CustomBottomNav extends StatefulWidget {
  const CustomBottomNav({super.key, this.initialIndex=2});
  final int initialIndex;
  
  @override
  State<CustomBottomNav> createState() => _CustomBottomNavState();
}

class _CustomBottomNavState extends State<CustomBottomNav> {
  int _selectedIndex = 0;
  @override
  void initState() {
    super.initState();
    _selectedIndex = widget.initialIndex; // Inizia dall'indice passato (Home = 2)
  }

  final List<Widget> _pages = [
    const Center(child: Text('Schermata Mappa', style: TextStyle(color: Color(0xFF2D3748), fontSize: 24))),
    const ListaUtentiPage(),
    const HomePage(),
    const Center(child: Text('Schermata Azioni', style: TextStyle(color: Color(0xFF2D3748), fontSize: 24))),
    const ProfilePage(),
  ];

  final List<IconData> _icons = [
    Icons.map_outlined,
    Icons.chat_bubble_outline_rounded,
    Icons.home_outlined,
    Icons.notifications_outlined,
    Icons.person_outline_rounded,
  ];

  final List<String> _labels = [
    "Mappa",
    "Chat",
    "Home",
    "Notifiche",
    "Profilo"
  ];

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.of(context).size.width;
    final tabWidth = screenWidth / _icons.length;

    return Scaffold(
      backgroundColor: const Color(0xFFF7F9FC), // Sfondo pastello coordinato
      body: Stack(
        children: [
          _pages[_selectedIndex],
          
          // Barra inferiore bianca pulita con bordi arrotondati
          Positioned(
            bottom: 0,
            left: 0,
            right: 0,
            child: Container(
              height: 80,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: const BorderRadius.only(
                  topLeft: Radius.circular(24),
                  topRight: Radius.circular(24),
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.04),
                    blurRadius: 10,
                    offset: const Offset(0, -4),
                  ),
                ],
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: List.generate(_icons.length, (index) {
                  return GestureDetector(
                    onTap: () {
                      setState(() {
                        _selectedIndex = index;
                      });
                    },
                    child: SizedBox(
                      width: tabWidth,
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            _icons[index],
                            color: _selectedIndex == index
                                ? Colors.transparent
                                : Colors.grey.shade400,
                            size: 26,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            _labels[index],
                            style: TextStyle(
                              color: _selectedIndex == index
                                  ? const Color(0xFF2D3748)
                                  : Colors.grey.shade400,
                              fontWeight: _selectedIndex == index
                                  ? FontWeight.bold
                                  : FontWeight.normal,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }),
              ),
            ),
          ),

          // Cerchio animato fluttuante con i toni del bluette pastello
          AnimatedPositioned(
            duration: const Duration(milliseconds: 300),
            curve: Curves.easeOutBack,
            left: (_selectedIndex * tabWidth) + (tabWidth / 2) - 35,
            bottom: 45,
            child: Container(
              width: 70,
              height: 70,
              decoration: BoxDecoration(
                color: Colors.white,
                shape: BoxShape.circle,
                border: Border.all(
                  color: const Color(0xFFE8F0FE), // Bordo in blu chiaro pastello
                  width: 6,
                ),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFF5C6AC4).withValues(alpha: 0.15),
                    blurRadius: 8,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Icon(
                _icons[_selectedIndex],
                color: const Color(0xFF5C6AC4), // Icona in bluette pastello
                size: 30,
              ),
            ),
          ),
        ],
      ),
    );
  }
}