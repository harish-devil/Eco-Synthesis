import 'package:flutter/material.dart';
import 'dart:convert';
import 'dart:async';
import 'dart:math';
import 'package:http/http.dart' as http;
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:geolocator/geolocator.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:audioplayers/audioplayers.dart';
import 'package:google_generative_ai/google_generative_ai.dart'; // ADDED GEMINI

class AqiMonitorScreen extends StatefulWidget {
  const AqiMonitorScreen({super.key});

  @override
  State<AqiMonitorScreen> createState() => _AqiMonitorScreenState();
}

class _AqiMonitorScreenState extends State<AqiMonitorScreen> {
  // --- CONFIGURATION ---
  final String waqiApiKey = "YOUR_WAQI_API_KEY_HERE";
  final String openWeatherApiKey = "YOUR_OPENWEATHER_API_KEY_HERE";

  // YOUR GEMINI API KEY!
  static const String _geminiApiKey = 'YOUR_GEMINI_API_KEY_HERE';

  // --- STATE VARIABLES ---
  final TextEditingController _searchController = TextEditingController();
  final MapController _mapController = MapController();
  final AudioPlayer _audioPlayer = AudioPlayer();

  bool _isLoading = false;
  bool _isOffline = false;

  List<dynamic> _searchResults = [];
  Timer? _debounce;

  // Data Variables
  String _cityName = "Tap 'Locate Me' or Search";
  int _aqi = 0;
  String _dominentPol = "--";
  Map<String, dynamic> _iaqi = {};
  List<dynamic> _forecastData = [];
  String _weatherDesc = "--";
  String _temperature = "--";
  String _humidity = "--";
  String _windSpeed = "--";
  String _currentAdvice = "Welcome! Tap the GPS button to find your location.";

  // Map
  LatLng _mapCenter = const LatLng(12.4996, 78.5685);
  final double _initialZoom = 13.0;

  @override
  void initState() {
    super.initState();
    _loadCachedData();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  // --- 1. SMART SEARCH LOGIC (Suggestions + Pincode) ---
  void _onSearchChanged(String query) {
    if (_debounce?.isActive ?? false) _debounce!.cancel();

    _debounce = Timer(const Duration(milliseconds: 800), () {
      if (query.isNotEmpty) {
        _fetchSuggestions(query);
      } else {
        setState(() => _searchResults = []);
      }
    });
  }

  Future<void> _fetchSuggestions(String query) async {
    bool isPincode = RegExp(r'^\d+$').hasMatch(query);
    String url;
    if (isPincode) {
      url = "http://api.openweathermap.org/geo/1.0/zip?zip=$query,IN&appid=$openWeatherApiKey";
    } else {
      url = "http://api.openweathermap.org/geo/1.0/direct?q=$query&limit=5&appid=$openWeatherApiKey";
    }

    try {
      final response = await http.get(Uri.parse(url));
      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        setState(() {
          if (isPincode) {
            _searchResults = [data];
          } else {
            _searchResults = data;
          }
        });
      }
    } catch (e) {
      debugPrint("Search Error: $e");
    }
  }

  void _selectLocation(dynamic location) {
    FocusScope.of(context).unfocus();
    setState(() {
      _searchResults = [];
      _searchController.text = location['name'] ?? "";
    });

    double lat = (location['lat'] as num).toDouble();
    double lng = (location['lon'] ?? location['lng'] as num).toDouble();

    _mapController.move(LatLng(lat, lng), 13.0);
    fetchData(lat, lng);
  }

  // --- 2. GPS LOCATION FEATURE ---
  Future<void> _getUserLocation() async {
    setState(() => _isLoading = true);
    try {
      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied) {
          throw Exception("Location permissions are denied");
        }
      }

      const LocationSettings locationSettings = LocationSettings(
        accuracy: LocationAccuracy.high,
        distanceFilter: 100,
      );

      Position position = await Geolocator.getCurrentPosition(locationSettings: locationSettings);

      _mapController.move(LatLng(position.latitude, position.longitude), 13.0);
      await fetchData(position.latitude, position.longitude);

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("📍 Located successfully!")));

    } catch (e) {
      if (!mounted) return;
      _handleError("GPS Error: ${e.toString()}");
    }
  }

  // --- 3. OFFLINE DATA FEATURE ---
  Future<void> _saveToCache(Map<String, dynamic> aqiData, Map<String, dynamic> weatherData) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('cached_aqi', json.encode(aqiData));
    await prefs.setString('cached_weather', json.encode(weatherData));
    await prefs.setString('last_city', _cityName);
  }

  Future<void> _loadCachedData() async {
    final prefs = await SharedPreferences.getInstance();

    if (prefs.containsKey('cached_aqi') && prefs.containsKey('cached_weather')) {
      final aqiData = json.decode(prefs.getString('cached_aqi')!);
      final weatherData = json.decode(prefs.getString('cached_weather')!);

      _updateUI(aqiData['data'], weatherData);

      if (!mounted) return;

      setState(() {
        _cityName = "${prefs.getString('last_city') ?? 'Offline Location'} (Offline)";
        _isOffline = true;
        _currentAdvice = "⚠️ No Internet. Showing last saved data.";
      });

      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("Loaded data from storage (Offline Mode)"), backgroundColor: Colors.orange)
      );

    } else {
      if (!mounted) return;
      setState(() {
        _currentAdvice = "No internet and no saved data. Connect to Wi-Fi.";
      });
    }
  }

  // --- DATA FETCHING ---
  Future<void> fetchData(double lat, double lng) async {
    setState(() { _isLoading = true; _isOffline = false; });
    try {
      final aqiUrl = Uri.parse('https://api.waqi.info/feed/geo:$lat;$lng/?token=$waqiApiKey');
      final weatherUrl = Uri.parse('https://api.openweathermap.org/data/2.5/weather?lat=$lat&lon=$lng&appid=$openWeatherApiKey&units=metric');

      final aqiRes = await http.get(aqiUrl);
      final weatherRes = await http.get(weatherUrl);

      if (aqiRes.statusCode == 200 && weatherRes.statusCode == 200) {
        final aqiData = json.decode(aqiRes.body);
        final weatherData = json.decode(weatherRes.body);

        if (aqiData['status'] == 'ok') {
          _updateUI(aqiData['data'], weatherData);
          _saveToCache(aqiData, weatherData);
          setState(() {
            _mapCenter = LatLng(lat, lng);
            _isLoading = false;
          });
        }
      } else {
        throw Exception("API Error");
      }
    } catch (e) {
      _handleError("Internet Error. Loading Offline Data...");
      _loadCachedData();
    }
  }

  void _updateUI(dynamic d, dynamic w) {
    setState(() {
      _cityName = d['city']['name'];
      _aqi = int.tryParse(d['aqi'].toString()) ?? 0;
      _dominentPol = d['dominentpol'] ?? "pm25";
      _iaqi = d['iaqi'] ?? {};
      _currentAdvice = "🤖 Generating live AI health advice..."; // Temporary text while API thinks

      if (d.containsKey('forecast') && d['forecast']['daily'] != null) {
        if (d['forecast']['daily']['pm25'] != null) {
          _forecastData = d['forecast']['daily']['pm25'];
        }
      }
      _weatherDesc = w['weather'][0]['description'];
      _temperature = "${w['main']['temp'].toStringAsFixed(1)}°C";
      _humidity = "${w['main']['humidity']}%";
      _windSpeed = "${w['wind']['speed']} m/s";
    });

    _checkAndPlayAlarm();

    // 🔥 TRIGGER THE NEW LIVE GEMINI API
    _generateLiveGeminiAdvice(_aqi, _dominentPol, _temperature, _humidity, _windSpeed, _weatherDesc);
  }

  // =====================================================================
  // UPDATED TRUE AI LIVE ADVICE GENERATOR (WITH TIMEOUT & LOGGING)
  // =====================================================================
  Future<void> _generateLiveGeminiAdvice(int aqi, String domPol, String temp, String hum, String wind, String weather) async {
    // Reset advice to loading state
    if (mounted) {
      setState(() {
        _currentAdvice = "🤖 Generating live AI health advice...";
      });
    }

    try {
      final model = GenerativeModel(
        model: 'gemini-2.5-flash', // Use the -latest tag
        apiKey: _geminiApiKey,
      );

      final prompt = '''
      Act as an expert environmental health advisor.
      Current local conditions:
      - Air Quality Index (AQI): $aqi
      - Primary Pollutant: $domPol
      - Weather: $weather
      - Temperature: $temp
      - Humidity: $hum
      - Wind Speed: $wind

      Give a single, punchy, 1-sentence actionable health advice for the user based strictly on combining these specific metrics. Keep it under 15 words so it fits on a scrolling ticker perfectly. Do not use quotes.
      ''';

      // We added a 15-second timeout so it never hangs forever!
      final response = await model.generateContent([Content.text(prompt)]).timeout(
        const Duration(seconds: 15),
        onTimeout: () {
          throw TimeoutException("Gemini API took too long to respond (15+ seconds).");
        },
      );

      if (mounted) {
        setState(() {
          _currentAdvice = response.text?.trim().replaceAll('\n', ' ') ?? "Stay safe and monitor local conditions.";
        });
      }
    } catch (e) {
      // This will print the EXACT error to your Windows Debug Console for this screen
      debugPrint("🚨 GEMINI AQI MONITOR ERROR: $e");

      // THE HYBRID FALLBACK: If Gemini fails, use your hardcoded list!
      if (mounted) {
        setState(() {
          _currentAdvice = _getHardcodedFallbackAdvice(aqi);
        });
      }
    }
  }

  // --- SOUND LOGIC ---
  void _checkAndPlayAlarm() async {
    if (_aqi > 150) {
      try {
        await _audioPlayer.stop();
        await _audioPlayer.play(AssetSource('alarm.mp3'));
      } catch (e) {
        debugPrint("Error playing audio: $e");
      }
    } else {
      await _audioPlayer.stop();
    }
  }

  Future<void> searchByCity(String city) async {
    setState(() { _isLoading = true; });
    try {
      final url = Uri.parse('http://api.openweathermap.org/geo/1.0/direct?q=$city&limit=1&appid=$openWeatherApiKey');
      final response = await http.get(url);
      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data.isNotEmpty) {
          double lat = data[0]['lat'];
          double lng = data[0]['lon'];
          _mapController.move(LatLng(lat, lng), 13.0);
          await fetchData(lat, lng);
          return;
        }
      }
      throw Exception("City not found");
    } catch (e) {
      _handleError("City not found.");
    }
  }

  void _handleError(String msg) {
    setState(() => _isLoading = false);
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg), backgroundColor: Colors.red));
  }

  Widget _buildSosAlert() {
    if (_aqi > 150) {
      return Container(
        margin: const EdgeInsets.only(bottom: 15),
        padding: const EdgeInsets.all(15),
        decoration: BoxDecoration(
          color: Colors.red.shade900,
          borderRadius: BorderRadius.circular(10),
          boxShadow: [const BoxShadow(color: Colors.redAccent, blurRadius: 10, spreadRadius: 2)],
        ),
        child: Row(
          children: [
            const Icon(Icons.warning_amber_rounded, color: Colors.white, size: 40),
            const SizedBox(width: 15),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: const [
                  Text("SOS: HAZARDOUS AIR DETECTED", style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16)),
                  Text("Wear N95 Mask. Avoid Outdoor Exertion. Close Windows.", style: TextStyle(color: Colors.white70, fontSize: 12)),
                ],
              ),
            ),
          ],
        ),
      );
    }
    return const SizedBox.shrink();
  }

  // --- LAB PLANNER ALGORITHM ---
  Map<String, dynamic> _generateLabAdvice(int aqi, String tempStr, String humStr, String windStr) {
    double temp = double.tryParse(tempStr.replaceAll(RegExp(r'[^0-9.]'), '')) ?? 30.0;
    int humidity = int.tryParse(humStr.replaceAll(RegExp(r'[^0-9]'), '')) ?? 50;
    double wind = double.tryParse(windStr.replaceAll(RegExp(r'[^0-9.]'), '')) ?? 2.0;

    if (aqi > 200) {
      return {
        "text": "HAZARDOUS Air Quality. Fume hood exhaust may contribute to local smog toxicity. Limit non-essential synthesis causing VOC emissions today.",
        "type": "⛔ RESTRICTED: High Emission Protocols",
        "color": Colors.red.shade100,
        "icon": Icons.cloud_off
      };
    }
    if (humidity > 70) {
      return {
        "text": "High Humidity (>70%). Moisture-sensitive reagents (NaH, LAH, Grignard, ZnCl2) will degrade rapidly. Weigh chemicals quickly or use a glovebox.",
        "type": "💧 Recommended: Aqueous / Phase-Transfer",
        "color": Colors.blue.shade100,
        "icon": Icons.water_drop
      };
    }
    if (humidity < 30) {
      return {
        "text": "Low Humidity (<30%). High risk of Static Electricity sparks. Ground all glassware and drums when pouring Class A flammables (Ether, Hexane, Pentane).",
        "type": "⚡ Warning: Static Discharge Risk",
        "color": Colors.orange.shade100,
        "icon": Icons.flash_on
      };
    }
    if (temp > 35) {
      return {
        "text": "High Ambient Temp (>35°C). Low-boiling solvents (DCM, Ether, Acetone) will evaporate fast, altering concentration. Use chilled condensers or switch to higher boiling analogs (2-MeTHF, Toluene).",
        "type": "🔥 Risk: Solvent Loss / Pressure Buildup",
        "color": Colors.deepOrange.shade100,
        "icon": Icons.thermostat
      };
    }
    if (temp < 15) {
      return {
        "text": "Low Ambient Temp (<15°C). Reaction kinetics may be sluggish. Viscosity of oils/polymers will increase. Watch for premature crystallization in saturated solutions.",
        "type": "❄️ Alert: Slow Kinetics / Crystallization",
        "color": Colors.cyan.shade100,
        "icon": Icons.ac_unit
      };
    }
    if (wind > 8.0) {
      return {
        "text": "High External Wind detected. This can create back-drafts in building exhaust systems. Lower fume hood sashes completely when not actively manipulating.",
        "type": "💨 Warning: Fume Hood Containment",
        "color": Colors.yellow.shade100,
        "icon": Icons.air
      };
    }
    return {
      "text": "Optimal Lab Conditions. Air is clean, temp is moderate, and humidity is stable. Ideal for sensitive high-purity synthesis, recrystallization, or spectroscopy.",
      "type": "✅ Green Light: All Operations",
      "color": Colors.green.shade100,
      "icon": Icons.check_circle_outline
    };
  }

  // --- HARDCODED FALLBACK DATABASE (Only used if Gemini fails) ---
  String _getHardcodedFallbackAdvice(int aqi) {
    List<String> advices;
    if (aqi <= 50) {
      advices = [
        "The air is pristine! Open your windows wide and let nature in.",
        "Perfect time for a morning jog. Breathe freely!",
        "Take a cup of tea by the window and enjoy the view.",
      ];
    } else if (aqi <= 100) {
      advices = [
        "Air quality is acceptable. Enjoy your day!",
        "It's okay to be outside, but sensitive people should watch out.",
        "Good day for a walk, but maybe avoid heavy traffic areas.",
      ];
    } else if (aqi <= 150) {
      advices = [
        "Sensitive groups: Please wear a mask when travelling.",
        "Asthma patients should keep inhalers ready.",
        "Avoid long runs near busy roads today.",
      ];
    } else if (aqi <= 200) {
      advices = [
        "Unhealthy air detected. Wear a mask outside!",
        "Avoid prolonged outdoor exposure.",
        "Everyone may begin to experience health effects.",
      ];
    } else {
      advices = [
        "HAZARDOUS! Do not go outside unless absolutely necessary.",
        "Emergency conditions. Wear an N95 mask immediately.",
        "Seal your windows and doors. Do not let outside air in.",
      ];
    }
    return advices[Random().nextInt(advices.length)];
  }

  // ---UI BUILD ---
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("Eco-Sense Live Monitor"),
        backgroundColor: Colors.blueGrey.shade900,
        foregroundColor: Colors.white,
        actions: [
          if (_isOffline)
            const Padding(padding: EdgeInsets.only(right: 15), child: Icon(Icons.wifi_off, color: Colors.redAccent))
        ],
      ),

      floatingActionButton: FloatingActionButton(
        onPressed: _getUserLocation,
        backgroundColor: Colors.teal,
        child: const Icon(Icons.my_location, color: Colors.white),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              controller: _searchController,
              decoration: InputDecoration(
                hintText: "Search city (e.g., Vellore) or Pincode (635601)",
                prefixIcon: const Icon(Icons.search),
                suffixIcon: IconButton(icon: const Icon(Icons.arrow_forward, color: Colors.teal), onPressed: () => searchByCity(_searchController.text)),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                filled: true, fillColor: Colors.white,
              ),
              onChanged: _onSearchChanged,
            ),

            if (_searchResults.isNotEmpty)
              Container(
                margin: const EdgeInsets.only(top: 5),
                decoration: BoxDecoration(color: Colors.white, border: Border.all(color: Colors.grey.shade300), borderRadius: BorderRadius.circular(8)),
                constraints: const BoxConstraints(maxHeight: 200),
                child: ListView.builder(
                  shrinkWrap: true,
                  itemCount: _searchResults.length,
                  itemBuilder: (context, index) {
                    final item = _searchResults[index];
                    String title = item['name'] ?? "Unknown";
                    String subtitle = "${item['state'] ?? ''}, ${item['country'] ?? ''}";
                    if (item.containsKey('zip')) title = "Pincode: ${item['zip']}";

                    return ListTile(
                      leading: const Icon(Icons.location_on, color: Colors.teal),
                      title: Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
                      subtitle: Text(subtitle),
                      onTap: () => _selectLocation(item),
                    );
                  },
                ),
              ),

            const SizedBox(height: 15),

            Container(
              height: 300,
              decoration: BoxDecoration(borderRadius: BorderRadius.circular(15), border: Border.all(color: Colors.blueGrey.shade200), boxShadow: [BoxShadow(color: Colors.black12, blurRadius: 5)]),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(15),
                child: FlutterMap(
                  mapController: _mapController,
                  options: MapOptions(
                    initialCenter: _mapCenter,
                    initialZoom: _initialZoom,
                    onTap: (tapPosition, point) { setState(() { _mapCenter = point; }); fetchData(point.latitude, point.longitude); },
                  ),
                  children: [
                    TileLayer(
                      urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                      userAgentPackageName: 'com.sjc.innovathon.eco_synthesis',
                      errorImage: const NetworkImage('https://via.placeholder.com/256x256?text=Offline'),
                    ),
                    MarkerLayer(markers: [Marker(point: _mapCenter, width: 80, height: 80, child: const Icon(Icons.location_on, color: Colors.red, size: 40))]),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 20),
            const Text("Tap map or GPS button to locate", textAlign: TextAlign.center, style: TextStyle(color: Colors.grey, fontSize: 12)),
            const SizedBox(height: 20),

            if (_isLoading) const Center(child: CircularProgressIndicator())
            else ...[
              _buildSosAlert(),

              Text(_cityName, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Colors.blueGrey), textAlign: TextAlign.center),
              const SizedBox(height: 5),
              Text("Primary Pollutant: $_dominentPol", style: const TextStyle(fontSize: 14, color: Colors.grey, fontWeight: FontWeight.bold), textAlign: TextAlign.center),
              const SizedBox(height: 10),

              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(child: Container(
                      padding: const EdgeInsets.all(15),
                      decoration: BoxDecoration(gradient: LinearGradient(colors: _getAqiColors(_aqi), begin: Alignment.topLeft, end: Alignment.bottomRight), borderRadius: BorderRadius.circular(15)),
                      child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [const Text("AQI", style: TextStyle(color: Colors.white70)), Text("$_aqi", style: const TextStyle(color: Colors.white, fontSize: 40, fontWeight: FontWeight.bold)), Text(_getHealthStatus(_aqi), style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12), textAlign: TextAlign.center)]),
                    )),
                    const SizedBox(width: 10),
                    Expanded(child: Container(
                      padding: const EdgeInsets.all(15),
                      decoration: BoxDecoration(color: Colors.blue.shade50, borderRadius: BorderRadius.circular(15), border: Border.all(color: Colors.blue.shade200)),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: [Text(_temperature, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: Colors.blueAccent)), Text(_weatherDesc, style: TextStyle(color: Colors.blueGrey.shade700, fontWeight: FontWeight.w500)), const Divider(), Row(children: [const Icon(Icons.water_drop, size: 14), const SizedBox(width: 5), Text(_humidity)]), Row(children: [const Icon(Icons.air, size: 14), const SizedBox(width: 5), Text(_windSpeed)])]),
                    )),
                  ],
                ),
              ),

              const SizedBox(height: 15),
              // THIS TICKER NOW DISPLAYS THE LIVE GEMINI AI TEXT!
              Container(height: 50, width: double.infinity, decoration: BoxDecoration(color: Colors.black87, borderRadius: BorderRadius.circular(8)), child: ClipRect(child: NewsTicker(text: "AI HEALTH ADVICE: $_currentAdvice", textStyle: const TextStyle(color: Colors.greenAccent, fontWeight: FontWeight.bold, fontSize: 16)))),

              const SizedBox(height: 20),
              const Text("🧪 AI Lab Planner (Chemo-Adaptive)", style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
              const SizedBox(height: 10),
              Builder(builder: (context) {
                var advice = _generateLabAdvice(_aqi, _temperature, _humidity, _windSpeed);
                return Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(color: advice['color'], borderRadius: BorderRadius.circular(15), border: Border.all(color: Colors.black12)),
                    child: Row(children: [
                      Icon(advice['icon'], size: 40, color: Colors.black54),
                      const SizedBox(width: 15),
                      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(advice['type'], style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                        const SizedBox(height: 5),
                        Text(advice['text'], style: const TextStyle(fontSize: 13, color: Colors.black87))
                      ]))
                    ])
                );
              }),

              const SizedBox(height: 20),
              const Text("Pollutant Breakdown (Tap for Info)", style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
              const SizedBox(height: 10),
              GridView.count(shrinkWrap: true, physics: const NeverScrollableScrollPhysics(), crossAxisCount: 3, childAspectRatio: 1.1, crossAxisSpacing: 8, mainAxisSpacing: 8, children: [
                _buildPollutantCard("PM2.5", _iaqi['pm25'], "µg/m³"), _buildPollutantCard("PM10", _iaqi['pm10'], "µg/m³"), _buildPollutantCard("NO₂", _iaqi['no2'], "ppb"),
                _buildPollutantCard("O₃", _iaqi['o3'], "ppb"), _buildPollutantCard("CO", _iaqi['co'], "ppm"), _buildPollutantCard("SO₂", _iaqi['so2'], "ppb"),
              ]),

              const SizedBox(height: 20),
              const Text("5-Day Forecast", style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
              const SizedBox(height: 10),
              Container(height: 160, padding: const EdgeInsets.all(10), decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(15), border: Border.all(color: Colors.grey.shade200)), child: _forecastData.isEmpty ? const Center(child: Text("No forecast available.")) : Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, crossAxisAlignment: CrossAxisAlignment.end, children: _forecastData.take(5).map((day) { int val = int.tryParse(day['avg'].toString()) ?? 0; String dateStr = day['day'].toString(); return _buildBar(_formatForecastDate(dateStr), val); }).toList())),
              const SizedBox(height: 50),
            ],
          ],
        ),
      ),
    );
  }

  // --- HELPERS ---
  Widget _buildPollutantCard(String name, dynamic data, String unit) {
    String value = (data != null) ? data['v'].toString() : "-";
    Map<String, String> chemicalInfo = {
      "PM2.5": "Fine Particulate Matter (<2.5µm).\n\nSources: Vehicle exhaust, combustion. Penetrates deep into lungs.",
      "PM10": "Coarse Particulate Matter (<10µm).\n\nSources: Dust, pollen, mold. Causes upper respiratory irritation.",
      "NO₂": "Nitrogen Dioxide.\n\nSources: High-temp combustion (cars, power plants). Precursor to ozone and acid rain.",
      "O₃": "Ground-level Ozone.\n\nSources: Reaction between VOCs and NOx in sunlight. Respiratory irritant.",
      "CO": "Carbon Monoxide.\n\nSources: Incomplete combustion (cars, stoves). Reduces oxygen delivery.",
      "SO₂": "Sulfur Dioxide.\n\nSources: Burning coal/oil. Causes acid rain and lung constriction."
    };
    return GestureDetector(onTap: () { showDialog(context: context, builder: (ctx) => AlertDialog(title: Text("$name Profile", style: const TextStyle(color: Colors.teal)), content: Text(chemicalInfo[name] ?? "Data loading..."), actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text("Close"))])); }, child: Container(decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(10), border: Border.all(color: Colors.blueGrey.shade100)), child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [Text(name, style: TextStyle(color: Colors.blueGrey.shade400, fontWeight: FontWeight.bold, fontSize: 12)), const SizedBox(height: 4), Text(value, style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.blueGrey.shade800)), const SizedBox(height: 2), Text(unit, style: const TextStyle(fontSize: 10, color: Colors.grey)), const SizedBox(height: 5), const Icon(Icons.info_outline, size: 14, color: Colors.teal)])));
  }

  Widget _buildBar(String label, int value) {
    return Column(mainAxisAlignment: MainAxisAlignment.end, children: [Text("$value", style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold)), const SizedBox(height: 4), Container(width: 16, height: (value * 0.6).clamp(5.0, 100.0).toDouble(), decoration: BoxDecoration(color: _getAqiColors(value)[0], borderRadius: BorderRadius.circular(4))), const SizedBox(height: 4), Text(label, style: const TextStyle(fontSize: 10, color: Colors.grey))]);
  }

  String _formatForecastDate(String dateStr) { try { DateTime date = DateTime.parse(dateStr); List<String> weekdays = ["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"]; return "${weekdays[date.weekday - 1]} ${date.day}"; } catch (e) { return dateStr.substring(5); } }
  List<Color> _getAqiColors(int aqi) { if (aqi <= 50) return [Colors.green, Colors.greenAccent]; if (aqi <= 100) return [Colors.yellow.shade700, Colors.yellow]; if (aqi <= 150) return [Colors.orange, Colors.deepOrange]; if (aqi <= 200) return [Colors.red, Colors.redAccent]; if (aqi <= 300) return [Colors.purple, Colors.deepPurple]; return [Colors.brown, Colors.brown.shade800]; }
  String _getHealthStatus(int aqi) { if (aqi <= 50) return "Good"; if (aqi <= 100) return "Moderate"; if (aqi <= 150) return "Sensitive Groups"; if (aqi <= 200) return "Unhealthy"; if (aqi <= 300) return "Very Unhealthy"; return "Hazardous"; }
}

// NEWS TICKER WITH CRASH FIX
class NewsTicker extends StatefulWidget {
  final String text;
  final TextStyle textStyle;
  const NewsTicker({super.key, required this.text, required this.textStyle});
  @override
  State<NewsTicker> createState() => _NewsTickerState();
}

class _NewsTickerState extends State<NewsTicker> with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late ScrollController _scrollController;

  @override
  void initState() {
    super.initState();
    _scrollController = ScrollController();
    _controller = AnimationController(vsync: this, duration: const Duration(seconds: 10))
      ..addListener(() {
        if (mounted && _scrollController.hasClients && _scrollController.position.hasContentDimensions) {
          if (_scrollController.offset >= _scrollController.position.maxScrollExtent) {
            _scrollController.jumpTo(0.0);
          } else {
            _scrollController.jumpTo(_scrollController.offset + 1.0);
          }
        }
      });

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _controller.repeat();
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    String displayText = "${widget.text}          ${widget.text}          ${widget.text}";
    return ListView(
        controller: _scrollController,
        scrollDirection: Axis.horizontal,
        physics: const NeverScrollableScrollPhysics(),
        children: [Center(child: Text(displayText, style: widget.textStyle))]
    );
  }
}
