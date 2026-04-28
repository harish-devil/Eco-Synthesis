import 'package:flutter/material.dart';
import 'aqi_monitor_screen.dart'; // Your existing AQI code
import 'solvent_check_screen.dart'; // Your new Solvent Checker
import 'green_synthesis_screen.dart'; // UNCOMMENT THIS when you have the file

class HomeNavScreen extends StatefulWidget {
  const HomeNavScreen({super.key});

  @override
  State<HomeNavScreen> createState() => _HomeNavScreenState();
}

class _HomeNavScreenState extends State<HomeNavScreen> {
  int _currentIndex = 0;

  // List of your 3 Main Features
  final List<Widget> _screens = [
    const AqiMonitorScreen(),
    const SolventCheckScreen(),
    const GreenSynthesisScreen(), // <--- USE THE REAL SCREEN HERE
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(
        index: _currentIndex,
        children: _screens,
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _currentIndex,
        onDestinationSelected: (index) {
          setState(() {
            _currentIndex = index;
          });
        },
        backgroundColor: Colors.white,
        indicatorColor: Colors.teal.shade100,
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.cloud_outlined),
            selectedIcon: Icon(Icons.cloud, color: Colors.teal),
            label: 'AQI Monitor',
          ),
          NavigationDestination(
            icon: Icon(Icons.book_outlined),
            selectedIcon: Icon(Icons.book, color: Colors.indigo),
            label: 'CRC Checker',
          ),
          NavigationDestination(
            icon: Icon(Icons.compost_outlined), // or Icons.science
            selectedIcon: Icon(Icons.compost, color: Colors.green),
            label: 'Green Synth',
          ),
        ],
      ),
    );
  }
}

// --- Temporary Placeholder until you link your real Green Synthesis screen ---
class PlaceholderScreen extends StatelessWidget {
  final String title;
  final IconData icon;
  const PlaceholderScreen({super.key, required this.title, required this.icon});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(title), backgroundColor: Colors.green),
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 80, color: Colors.grey),
            const SizedBox(height: 20),
            Text("$title\nComing Soon", textAlign: TextAlign.center, style: const TextStyle(fontSize: 20, color: Colors.grey)),
          ],
        ),
      ),
    );
  }
}