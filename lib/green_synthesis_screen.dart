import 'package:flutter/material.dart';
import 'dart:math';
import 'reaction_data.dart';
import 'chemistry_engine.dart';

class GreenSynthesisScreen extends StatefulWidget {
  const GreenSynthesisScreen({super.key});

  @override
  State<GreenSynthesisScreen> createState() => _GreenSynthesisScreenState();
}

class _GreenSynthesisScreenState extends State<GreenSynthesisScreen> {
  final TextEditingController _textController = TextEditingController();

  // Results Variables
  String _atomEconomy = "--";
  String _eFactor = "--";
  String _greenScore = "--";
  String _advice = "Enter a reaction to visualize mass balance."; // General notes
  String _methodUsed = ""; // "Database Lookup" or "AI Calculation"
  String _predictedEquation = "";

  // New Visual Data
  double _aeValue = 0.0;
  String _solventAdvice = ""; // Specific solvent warnings

  bool _showResults = false;

  void _runAnalysis(String input) {
    FocusScope.of(context).unfocus();

    // 1. Process the input (Database or Math)
    Map<String, dynamic> result = ChemicalParser.processInput(input);

    if (result.containsKey("error")) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(result['error']), backgroundColor: Colors.red),
      );
      setState(() => _showResults = false);
    } else {
      setState(() {
        _showResults = true;
        _aeValue = (result['atomEconomy'] as num).toDouble();
        _atomEconomy = "${_aeValue.toStringAsFixed(2)}%";
        _eFactor = (result['eFactor'] as num).toStringAsFixed(2);
        _greenScore = "${result['greenScore']}/5";

        // Fix: Use the variables to stop the linter warnings
        _advice = result['note'] ?? "No specific notes available.";
        _methodUsed = result['method'] ?? "Standard Analysis";

        if (result.containsKey('predictedReaction')) {
          _predictedEquation = "Predicted: ${result['predictedReaction']}";
          _textController.text = result['predictedReaction'];
        } else {
          _predictedEquation = "";
        }

        // 2. Run the Expanded Solvent Check
        _solventAdvice = _checkSolvents(input);
      });
    }
  }

  // --- EXPANDED SOLVENT ADVISOR ---
  String _checkSolvents(String input) {
    String lower = input.toLowerCase();

    // Database of Hazardous Solvents & Green Alternatives
    // Based on GSK / ACS Solvent Selection Guides
    Map<String, String> solventMap = {
      "benzene": "⚠️ Benzene (Carcinogen). Substitute with Toluene or Xylenes.",
      "c6h6": "⚠️ Benzene (Carcinogen). Substitute with Toluene or Xylenes.",
      "carbon tetrachloride": "⛔ CCl4 (Ozone Depleting/Toxic). Use DCM or Trifluorotoluene.",
      "ccl4": "⛔ CCl4 (Ozone Depleting/Toxic). Use DCM or Trifluorotoluene.",
      "chloroform": "⚠️ Chloroform (Suspect Carcinogen). Use DCM or Ethyl Acetate.",
      "chcl3": "⚠️ Chloroform (Suspect Carcinogen). Use DCM or Ethyl Acetate.",
      "dcm": "⚠️ Dichloromethane (High VOC/HAP). Use Ethyl Acetate or 2-MeTHF.",
      "dichloromethane": "⚠️ Dichloromethane (High VOC/HAP). Use Ethyl Acetate or 2-MeTHF.",
      "diethyl ether": "🔥 Ether (High Flammability/Peroxides). Use 2-MeTHF or MTBE.",
      "hexane": "⚠️ Hexane (Neurotoxic). Use Heptane.",
      "pentane": "🔥 Pentane (Very Volatile). Use Heptane.",
      "dmf": "⚠️ DMF (Reprotoxic). Use DMSO or NBP (N-butylpyrrolidinone).",
      "dmac": "⚠️ DMAC (Reprotoxic). Use DMSO.",
      "nmp": "⚠️ NMP (Reprotoxic). Use Cyrene or DMSO.",
      "1,4-dioxane": "⚠️ Dioxane (Carcinogen). Use 2-MeTHF or t-Amyl Methyl Ether.",
      "pyridine": "⚠️ Pyridine (Toxic). Use Et3N or inorganic bases if possible."
    };

    // Check input against database
    List<String> warnings = [];
    solventMap.forEach((toxic, advice) {
      if (lower.contains(toxic)) {
        warnings.add(advice);
      }
    });

    if (warnings.isNotEmpty) {
      return warnings.join("\n\n");
    }
    return "✅ Solvent Check: No high-risk solvents detected. Consider using Water or Ethanol for maximum sustainability.";
  }

  // --- POPUP HELPER ---
  void _showExplanation(String title, String description) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title, style: const TextStyle(color: Colors.teal)),
        content: Text(description),
        actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text("Close"))],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("Green Synthesis AI"),
        backgroundColor: Colors.teal.shade700,
        foregroundColor: Colors.white,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              "Reaction Analyzer",
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 10),

            Autocomplete<String>(
              optionsBuilder: (TextEditingValue textEditingValue) {
                if (textEditingValue.text == '') return const Iterable<String>.empty();
                return reactionDatabase.keys.where((String option) {
                  return option.toLowerCase().contains(textEditingValue.text.toLowerCase());
                });
              },
              onSelected: (String selection) {
                _textController.text = selection;
                _runAnalysis(selection);
              },
              fieldViewBuilder: (context, controller, focusNode, onFieldSubmitted) {
                if (_textController.text.isNotEmpty && controller.text.isEmpty) {
                  controller.text = _textController.text;
                }
                return TextField(
                  controller: controller,
                  focusNode: focusNode,
                  onSubmitted: (value) {
                    _textController.text = value;
                    _runAnalysis(value);
                  },
                  decoration: InputDecoration(
                    hintText: "e.g., Hexane + Benzene",
                    prefixIcon: const Icon(Icons.science),
                    suffixIcon: IconButton(
                      icon: const Icon(Icons.arrow_forward, color: Colors.teal),
                      onPressed: () {
                        _textController.text = controller.text;
                        _runAnalysis(controller.text);
                      },
                    ),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                    filled: true,
                    fillColor: Colors.white,
                  ),
                );
              },
            ),

            const SizedBox(height: 20),

            if (_showResults) ...[
              if (_predictedEquation.isNotEmpty)
                Container(
                  padding: const EdgeInsets.all(10),
                  margin: const EdgeInsets.only(bottom: 15),
                  decoration: BoxDecoration(color: Colors.orange.shade50, borderRadius: BorderRadius.circular(8)),
                  child: Text(_predictedEquation, textAlign: TextAlign.center, style: TextStyle(color: Colors.orange.shade900, fontWeight: FontWeight.bold)),
                ),

              // --- FIX: Displaying _methodUsed ---
              Center(
                  child: Text(
                      "Analysis Source: $_methodUsed",
                      style: TextStyle(fontSize: 12, color: Colors.teal.shade800, fontStyle: FontStyle.italic)
                  )
              ),
              const SizedBox(height: 15),

              // --- CHART ---
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 120,
                    height: 120,
                    child: CustomPaint(
                      painter: AtomEconomyPainter(_aeValue),
                      child: Center(
                        child: Text(
                          "${_aeValue.toStringAsFixed(0)}%",
                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 20),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text("Mass Balance Visualizer", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                        const SizedBox(height: 10),
                        Row(children: [
                          Container(width: 12, height: 12, color: Colors.green),
                          const SizedBox(width: 8),
                          const Text("Utilized Product"),
                        ]),
                        const SizedBox(height: 5),
                        Row(children: [
                          Container(width: 12, height: 12, color: Colors.grey.shade300),
                          const SizedBox(width: 8),
                          const Text("Waste / By-products"),
                        ]),
                      ],
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 20),

              Row(
                children: [
                  Expanded(child: _buildResultCard("Atom Economy", _atomEconomy, Colors.green, "Efficiency of atoms converted to product.")),
                  const SizedBox(width: 10),
                  Expanded(child: _buildResultCard("E-Factor", _eFactor, Colors.blue, "Kg of waste per kg of product.")),
                ],
              ),

              const SizedBox(height: 10),

              // --- SOLVENT OPTIMIZER ---
              Container(
                padding: const EdgeInsets.all(15),
                decoration: BoxDecoration(
                  color: Colors.purple.shade50,
                  border: Border.all(color: Colors.purple.shade200),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Row(children: [
                      Icon(Icons.cached, color: Colors.purple),
                      SizedBox(width: 10),
                      Text("Solvent Optimization AI", style: TextStyle(fontWeight: FontWeight.bold, color: Colors.purple))
                    ]),
                    const SizedBox(height: 8),
                    Text(_solventAdvice, style: const TextStyle(fontSize: 14)),
                  ],
                ),
              ),

              const SizedBox(height: 20),

              _buildResultCard("Green Score", _greenScore, Colors.orange, "Overall Sustainability Rating (1-5)."),

              const SizedBox(height: 20),

              // --- FIX: Displaying _advice (General Notes) ---
              Container(
                padding: const EdgeInsets.all(15),
                decoration: BoxDecoration(
                  color: Colors.grey.shade100,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: Colors.grey.shade300),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text("Reaction Notes:", style: TextStyle(fontWeight: FontWeight.bold)),
                    const SizedBox(height: 5),
                    Text(_advice),
                  ],
                ),
              ),
            ]
          ],
        ),
      ),
    );
  }

  Widget _buildResultCard(String title, String value, Color color, String explanation) {
    return GestureDetector(
      onTap: () => _showExplanation(title, explanation),
      child: Container(
        padding: const EdgeInsets.all(15),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: color.withValues(alpha: 0.3)),
        ),
        child: Column(
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(title, style: TextStyle(color: color.withValues(alpha: 1.0), fontWeight: FontWeight.bold)),
                const SizedBox(width: 5),
                Icon(Icons.info_outline, size: 16, color: color.withValues(alpha: 0.7)),
              ],
            ),
            const SizedBox(height: 5),
            Text(value, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: Colors.black87)),
          ],
        ),
      ),
    );
  }
}

class AtomEconomyPainter extends CustomPainter {
  final double percentage;
  AtomEconomyPainter(this.percentage);

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = min(size.width / 2, size.height / 2);
    final strokeWidth = 12.0;

    final paintBg = Paint()
      ..color = Colors.grey.shade300
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth;

    final paintFg = Paint()
      ..color = Colors.green
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;

    canvas.drawCircle(center, radius - strokeWidth / 2, paintBg);

    double sweepAngle = 2 * pi * (percentage / 100);
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius - strokeWidth / 2),
      -pi / 2,
      sweepAngle,
      false,
      paintFg,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
}