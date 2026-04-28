import 'package:flutter/material.dart';
import 'green_synthesis_screen.dart'; // Links to your Chemistry Calculator
import 'aqi_monitor_screen.dart';     // Links to your new AI Monitor
import 'home_nav_screen.dart';

void main() {
  runApp(const EcoSynthesisApp());
}

class EcoSynthesisApp extends StatelessWidget {
  const EcoSynthesisApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Eco Synthesis 360',
      theme: ThemeData(
        primarySwatch: Colors.teal,
        scaffoldBackgroundColor: const Color(0xFFF5F5F5),
        useMaterial3: true,
      ),
      home: const HomeNavScreen(),
    );
  }
}

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Eco Synthesis 360'),
        centerTitle: true,
        elevation: 0,
        backgroundColor: Colors.teal.shade800,
        foregroundColor: Colors.white,
      ),
      body: Padding(
        padding: const EdgeInsets.all(20.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              "Choose Operation Mode",
              style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 30),

            // Card 1: Green Synthesis (Internal)
            _buildMenuCard(
              context,
              title: "Green Synthesis",
              subtitle: "Calculate Green Factors & Optimize Reactions",
              icon: Icons.science,
              color: Colors.teal.shade700,
              onTap: () {
                // Navigate to Green Synthesis Screen
                Navigator.push(context, MaterialPageRoute(builder: (context) => const GreenSynthesisScreen()));
              },
            ),

            const SizedBox(height: 20),

            // Card 2: Eco Monitor (External)
            _buildMenuCard(
              context,
              title: "Eco Monitor (AQI)",
              subtitle: "Real-time Air Quality & Forecasting",
              icon: Icons.public,
              color: Colors.blueGrey.shade700,
              onTap: () {
                // Navigate to AQI Monitor Screen
                Navigator.push(context, MaterialPageRoute(builder: (context) => const AqiMonitorScreen()));
              },
            ),

            const Spacer(),
            const Text(
              "Innovathon 2026 Entry",
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.grey),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMenuCard(BuildContext context, {required String title, required String subtitle, required IconData icon, required Color color, required VoidCallback onTap}) {
    return Card(
      elevation: 5,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(15),
        child: Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              // Using withValues to avoid deprecation warning
              colors: [color, color.withValues(alpha: 0.8)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(15),
          ),
          child: Row(
            children: [
              Icon(icon, size: 50, color: Colors.white),
              const SizedBox(width: 20),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Colors.white),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      subtitle,
                      style: const TextStyle(color: Colors.white70),
                    ),
                  ],
                ),
              ),
              const Icon(Icons.arrow_forward_ios, color: Colors.white54),
            ],
          ),
        ),
      ),
    );
  }
}