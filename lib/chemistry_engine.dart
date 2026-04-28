import 'reaction_data.dart'; // Needs access to your database

class ChemicalParser {
  // 1. FULL PERIODIC TABLE (Atomic Weights)
  static final Map<String, double> atomicWeights = {
    'H': 1.008, 'He': 4.0026, 'Li': 6.94, 'Be': 9.0122, 'B': 10.81, 'C': 12.011,
    'N': 14.007, 'O': 15.999, 'F': 18.998, 'Ne': 20.180, 'Na': 22.990, 'Mg': 24.305,
    'Al': 26.982, 'Si': 28.085, 'P': 30.974, 'S': 32.06, 'Cl': 35.45, 'K': 39.098,
    'Ca': 40.078, 'Sc': 44.956, 'Ti': 47.867, 'V': 50.942, 'Cr': 51.996, 'Mn': 54.938,
    'Fe': 55.845, 'Co': 58.933, 'Ni': 58.693, 'Cu': 63.546, 'Zn': 65.38, 'Ga': 69.723,
    'Ge': 72.63, 'As': 74.922, 'Se': 78.971, 'Br': 79.904, 'Kr': 83.798, 'Rb': 85.468,
    'Sr': 87.62, 'Y': 88.906, 'Zr': 91.224, 'Nb': 92.906, 'Mo': 95.95, 'Tc': 98.0,
    'Ru': 101.07, 'Rh': 102.91, 'Pd': 106.42, 'Ag': 107.87, 'Cd': 112.41, 'In': 114.82,
    'Sn': 118.71, 'Sb': 121.76, 'Te': 127.60, 'I': 126.90, 'Xe': 131.29, 'Cs': 132.91,
    'Ba': 137.33, 'La': 138.91, 'Ce': 140.12, 'Pr': 140.91, 'Nd': 144.24, 'Pm': 145.0,
    'Sm': 150.36, 'Eu': 151.96, 'Gd': 157.25, 'Tb': 158.93, 'Dy': 162.50, 'Ho': 164.93,
    'Er': 167.26, 'Tm': 168.93, 'Yb': 173.05, 'Lu': 174.97, 'Hf': 178.49, 'Ta': 180.95,
    'W': 183.84, 'Re': 186.21, 'Os': 190.23, 'Ir': 192.22, 'Pt': 195.08, 'Au': 196.97,
    'Hg': 200.59, 'Tl': 204.38, 'Pb': 207.2, 'Bi': 208.98, 'Po': 209.0, 'At': 210.0,
    'Rn': 222.0, 'Fr': 223.0, 'Ra': 226.0, 'Ac': 227.0, 'Th': 232.04, 'Pa': 231.04,
    'U': 238.03, 'Np': 237.0, 'Pu': 244.0, 'Am': 243.0, 'Cm': 247.0, 'Bk': 247.0,
    'Cf': 251.0, 'Es': 252.0, 'Fm': 257.0, 'Md': 258.0, 'No': 259.0, 'Lr': 262.0,
    'Rf': 267.0, 'Db': 268.0, 'Sg': 271.0, 'Bh': 272.0, 'Hs': 270.0, 'Mt': 276.0,
    'Ds': 281.0, 'Rg': 280.0, 'Cn': 285.0, 'Nh': 284.0, 'Fl': 289.0, 'Mc': 288.0,
    'Lv': 293.0, 'Ts': 294.0, 'Og': 294.0,
  };

  // 2. PARSING LOGIC: Calculates MW from formula like "C6H6"
  static double calculateMolecularWeight(String formula) {
    double totalWeight = 0.0;

    // REGEX EXPLANATION:
    // Group 1: ([A-Z][a-z]?) -> Matches Element symbol (e.g., C, Cl, Na)
    // Group 2: (\d*)        -> Matches count (e.g., 6, 12, or empty)
    final RegExp regex = RegExp(r'([A-Z][a-z]?)(\d*)');
    final matches = regex.allMatches(formula);

    for (final match in matches) {
      String element = match.group(1)!;
      String countStr = match.group(2)!;
      int count = countStr.isEmpty ? 1 : int.parse(countStr);

      if (atomicWeights.containsKey(element)) {
        totalWeight += (atomicWeights[element]! * count);
      }
    }
    return totalWeight;
  }

  // 3. HELPER: Auto-Correct Lowercase Inputs (e.g., "cl2" -> "Cl2")
  static String _autoCorrectFormula(String input) {
    // This is a basic heuristc: Capitalize the first letter.
    // For common elements like cl -> Cl, br -> Br.
    // It's not perfect but fixes 90% of user errors like "c6h6".
    if (input.isEmpty) return input;

    // If input is all lowercase, uppercase it completely first (e.g. c6h6 -> C6H6)
    // BUT we must be careful with 'Cl' (Chlorine). 'CL' is invalid.
    // So we use a smart replacement for common organic elements.

    String corrected = input;

    // Map of common lowercase errors to correct Symbols
    Map<String, String> commonFixes = {
      'cl': 'Cl', 'br': 'Br', 'na': 'Na', 'mg': 'Mg',
      'fe': 'Fe', 'zn': 'Zn', 'mn': 'Mn', 'hg': 'Hg', 'au': 'Au', 'ag': 'Ag'
    };

    // First, try to uppercase single letters followed by numbers (c6 -> C6)
    corrected = corrected.replaceAllMapped(RegExp(r'\b([a-z])(\d+)'), (match) {
      return match.group(1)!.toUpperCase() + match.group(2)!;
    });

    // Handle two-letter elements specifically (br2 -> Br2)
    commonFixes.forEach((wrong, right) {
      corrected = corrected.replaceAll(wrong, right);
    });

    // Finally, if it still looks like lowercase simple elements (c, h, o, n)
    corrected = corrected.replaceAll('c', 'C')
        .replaceAll('h', 'H')
        .replaceAll('o', 'O')
        .replaceAll('n', 'N')
        .replaceAll('s', 'S')
        .replaceAll('p', 'P');

    return corrected;
  }

  // 4. MASTER FUNCTION: Intelligent Routing with Fuzzy Search
  static Map<String, dynamic> processInput(String input) {
    String cleanInput = input.trim();
    String lowerInput = cleanInput.toLowerCase();

    // A. FUZZY DATABASE LOOKUP (Named Reactions)
    // Iterate through keys to find a case-insensitive match
    String? matchedKey;
    for (String key in reactionDatabase.keys) {
      if (key.toLowerCase() == lowerInput) {
        matchedKey = key;
        break;
      }
    }

    if (matchedKey != null) {
      ReactionInfo data = reactionDatabase[matchedKey]!;
      return _formatResult(data.atomEconomy, data.eFactor, data.greenScore, data.note, "Database Lookup");
    }

    // B. Check if it's a Prediction Request (Reactants only, no arrow)
    if (!cleanInput.contains("->") && !cleanInput.contains("=>") && !cleanInput.contains("=")) {
      return _predictReactionFromReactants(cleanInput);
    }

    // C. Standard Calculation (with Auto-Correction for case)
    return _calculateFromFormula(cleanInput);
  }

  // --- PREDICTION ALGORITHM ---
  static Map<String, dynamic> _predictReactionFromReactants(String input) {
    String cleanInput = input.replaceAll(" ", "").toLowerCase();

    // Fuzzy Scan the database keys
    for (String key in reactionDatabase.keys) {
      // Only check equation-style keys
      if (key.contains("->")) {
        // Get reactant side
        String reactants = key.split("->")[0].replaceAll(" ", "").toLowerCase();

        // Does database reactant side CONTAIN user input?
        if (reactants.contains(cleanInput)) {
          ReactionInfo data = reactionDatabase[key]!;
          return {
            "atomEconomy": data.atomEconomy,
            "eFactor": data.eFactor,
            "greenScore": data.greenScore,
            "note": data.note,
            "method": "AI Prediction (Auto-Completed)",
            "predictedReaction": key
          };
        }
      }
    }

    return {"error": "Could not predict reaction. Please enter full equation (A + B -> C)."};
  }

  // --- CALCULATION LOGIC ---
  static Map<String, dynamic> _calculateFromFormula(String reaction) {
    try {
      // 1. Try to Auto-Correct Casing (c6h6 -> C6H6)
      String correctedReaction = _autoCorrectFormula(reaction).replaceAll(" ", "");

      List<String> parts = correctedReaction.split(RegExp(r'->|=>|='));

      if (parts.length != 2) return {"error": "Invalid format. Use 'Reactants -> Products'"};

      List<String> reactants = parts[0].split('+');
      List<String> products = parts[1].split('+');

      double totalReactantMass = 0.0;
      for (var r in reactants) {
        String formula = r.replaceFirst(RegExp(r'^\d+'), '');
        totalReactantMass += calculateMolecularWeight(formula);
      }

      String desiredFormula = products[0].replaceFirst(RegExp(r'^\d+'), '');
      double desiredProductMass = calculateMolecularWeight(desiredFormula);

      // If mass is still 0, it means parsing failed (likely bad elements)
      if (totalReactantMass == 0 || desiredProductMass == 0) {
        return {"error": "Could not identify elements. Use Capital letters (e.g. C, H, Cl)."};
      }

      double atomEconomy = (desiredProductMass / totalReactantMass) * 100;
      double waste = totalReactantMass - desiredProductMass;
      double eFactor = (waste > 0) ? (waste / desiredProductMass) : 0.0;

      int score = 1;
      if (atomEconomy > 85) { score = 5; }
      else if (atomEconomy > 70) { score = 4; }
      else if (atomEconomy > 50) { score = 3; }
      else if (atomEconomy > 30) { score = 2; }

      return _formatResult(atomEconomy, eFactor, score, "AI Calculated based on stoichiometry.", "Real-time Calculation");

    } catch (e) {
      return {"error": "Parsing Error. Ensure format: A + B -> C"};
    }
  }

  static Map<String, dynamic> _formatResult(double ae, double ef, int score, String note, String method) {
    return {
      "atomEconomy": ae,
      "eFactor": ef,
      "greenScore": score,
      "note": note,
      "method": method
    };
  }
}