import 'package:flutter/material.dart';
import 'package:google_generative_ai/google_generative_ai.dart';
import 'solvent_data.dart'; // Keeping your awesome database!

class SolventCheckScreen extends StatefulWidget {
  const SolventCheckScreen({super.key});

  @override
  State<SolventCheckScreen> createState() => _SolventCheckScreenState();
}

class _SolventCheckScreenState extends State<SolventCheckScreen> {
  final TextEditingController _searchController = TextEditingController();

  // Database Variables
  Solvent? _selectedSolvent;
  String _statusMessage = "Enter a solvent to check its properties.";

  // AI Variables
  bool _isAiLoading = false;
  String _aiDeepDiveResponse = "";

  // YOUR API KEY GOES HERE!
  static const String _apiKey = 'YOUR_GEMINI_API_KEY_HERE';

  void _searchSolvent() {
    FocusScope.of(context).unfocus(); // Hide keyboard
    String query = _searchController.text.toLowerCase().trim();
    if (query.isEmpty) return;

    // Reset the UI states for a new search
    setState(() {
      _aiDeepDiveResponse = "";
      _isAiLoading = false;
    });

    try {
      // 1. Try to find it in the local database first!
      Solvent match = solventDatabase.firstWhere(
            (s) => s.name.toLowerCase() == query,
        orElse: () => throw Exception("Not found"),
      );

      // Found it! Show the local card.
      setState(() {
        _selectedSolvent = match;
        _statusMessage = "Found in Local Database!";
      });

    } catch (e) {
      // 2. NOT FOUND LOCALLY!
      setState(() {
        _selectedSolvent = null;
        _statusMessage = "Not found in local database.\nGenerating live data via Gemini AI...";
      });

      // Automatically run the AI function
      _generateAiDeepDive(query);
    }
  }

  // --- NEW AI DEEP DIVE FUNCTION ---
  Future<void> _generateAiDeepDive(String solventName) async {
    setState(() {
      _isAiLoading = true;
      _aiDeepDiveResponse = ""; // Clear old text
    });

    try {
      final model = GenerativeModel(
        model: 'gemini-2.5-flash',
        apiKey: _apiKey,
      );

      // PROMPT ENGINEERING FIX: Strictly forbidding Markdown formatting!
      final prompt = '''
      Act as an expert toxicologist and Green Chemist. Provide a concise, clear safety and sustainability report for the solvent: $solventName.
      Format the response clearly with exactly these 4 sections:
      1. Physical Properties (Chemical Type, Polarity Index, Boiling Point, Density, Green Status)
      2. Human Health Hazards
      3. Environmental Impact
      4. Disposal & Degradation
      5. Best Green Replacements

      CRITICAL RULES:
      - DO NOT use markdown formatting. 
      - DO NOT use asterisks (*) for bold text or bullets.
      - DO NOT use hashtags (#) for headers.
      - Use pure, plain text with standard dashes (-) for lists.
      - Keep it brief, highly scientific, and easy to read.
      - Don't go beyond 10 line or 300 words.
      ''';

      final content = [Content.text(prompt)];
      final response = await model.generateContent(content);

      setState(() {
        _aiDeepDiveResponse = response.text?.trim() ?? 'No analysis generated.';
        _isAiLoading = false;
      });
    } catch (e) {
      setState(() {
        _aiDeepDiveResponse = 'Error connecting to Gemini API. Please check your internet connection.';
        _isAiLoading = false;
      });
    }
  }

  // --- UI BUILDER ---
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("CRC Solvent Checker"),
        backgroundColor: Colors.indigo,
        foregroundColor: Colors.white,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            const Text(
              "Hybrid Database Integrated with Gemini AI",
              style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: Colors.grey),
            ),
            const SizedBox(height: 10),

            // SEARCH BAR
            TextField(
              controller: _searchController,
              decoration: InputDecoration(
                labelText: "Search Solvent (e.g. Toluene, Benzene)",
                hintText: "Type chemical name...",
                prefixIcon: const Icon(Icons.science, color: Colors.indigo),
                suffixIcon: IconButton(
                  icon: const Icon(Icons.search),
                  onPressed: _searchSolvent,
                ),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              ),
              onSubmitted: (_) => _searchSolvent(),
            ),
            const SizedBox(height: 20),

            // LOCAL RESULTS AREA
            if (_selectedSolvent != null) ...[
              _buildResultCard(_selectedSolvent!),
              const SizedBox(height: 20),

              // THE NEW AI BUTTON (Only shows if a local solvent was found AND AI hasn't run yet)
              if (_aiDeepDiveResponse.isEmpty && !_isAiLoading)
                ElevatedButton.icon(
                  icon: const Icon(Icons.auto_awesome),
                  label: const Text("Generate AI Deep-Dive Report"),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.amber.shade700,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 15, horizontal: 20),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                  onPressed: () => _generateAiDeepDive(_selectedSolvent!.name),
                ),
            ] else ...[
              // STATUS MESSAGE (Shows "Generating live data..." when not found)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                    color: Colors.grey.shade100,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: Colors.grey.shade300)
                ),
                child: Text(
                  _statusMessage,
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 16, color: Colors.blueGrey, fontWeight: FontWeight.bold),
                ),
              ),
            ],

            const SizedBox(height: 20),

            // THE AI LOADING SPINNER (Moved OUTSIDE the if/else so it always shows)
            if (_isAiLoading)
              const Padding(
                padding: EdgeInsets.all(20.0),
                child: Center(child: CircularProgressIndicator()),
              ),

            // THE AI RESULT BOX (Moved OUTSIDE the if/else so it always shows)
            if (_aiDeepDiveResponse.isNotEmpty && !_isAiLoading)
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(15),
                  border: Border.all(color: Colors.amber.shade400, width: 2),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.grey.withValues(alpha: 0.1),
                      spreadRadius: 2,
                      blurRadius: 5,
                    )
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Row(
                      children: [
                        Icon(Icons.auto_awesome, color: Colors.amber),
                        SizedBox(width: 10),
                        Expanded(
                          child: Text("Gemini AI Analysis", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
                        ),
                      ],
                    ),
                    const Divider(thickness: 1.5),
                    Text(
                      _aiDeepDiveResponse,
                      style: const TextStyle(fontSize: 15, height: 1.5, color: Colors.black87),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  // --- YOUR EXACT ORIGINAL CARD BUILDER ---
  Widget _buildResultCard(Solvent s) {
    Color statusColor;
    IconData statusIcon;

    switch (s.greenStatus) {
      case "Hazardous":
        statusColor = Colors.red.shade700;
        statusIcon = Icons.dangerous;
        break;
      case "Caution":
        statusColor = Colors.orange.shade800;
        statusIcon = Icons.warning_amber;
        break;
      default:
        statusColor = Colors.green.shade700;
        statusIcon = Icons.eco;
    }

    return Card(
      elevation: 5,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(child: Text(s.name.toUpperCase(), style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold))),
                Icon(statusIcon, color: statusColor, size: 40),
              ],
            ),
            const Divider(thickness: 1.5, height: 30),
            _buildRow("Chemical Type", s.type),
            _buildRow("Polarity Index", "${s.polarityIndex}"),
            _buildRow("Boiling Point", "${s.boilingPoint} °C"),
            const SizedBox(height: 20),
            Container(
              padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 12),
              decoration: BoxDecoration(
                  color: statusColor.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(8)
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text("Safety Status: ", style: TextStyle(fontWeight: FontWeight.bold, color: statusColor)),
                  Text(s.greenStatus, style: TextStyle(fontWeight: FontWeight.bold, color: statusColor, fontSize: 16)),
                ],
              ),
            ),
            if (s.alternative != "None") ...[
              const SizedBox(height: 15),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                    color: Colors.teal.shade50,
                    border: Border.all(color: Colors.teal.shade200),
                    borderRadius: BorderRadius.circular(8)
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text("🌱 GREEN ALTERNATIVE SUGGESTED:", style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.teal)),
                    const SizedBox(height: 4),
                    Text(s.alternative, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.teal)),
                  ],
                ),
              )
            ]
          ],
        ),
      ),
    );
  }

  Widget _buildRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: const TextStyle(color: Colors.black54, fontSize: 16)),
          Text(value, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
        ],
      ),
    );
  }
}