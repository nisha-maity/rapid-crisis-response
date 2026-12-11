import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:geolocator/geolocator.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'firebase_options.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  runApp(const MyApp());
}

// ─────────────────────────────────────────
//  ROOT
// ─────────────────────────────────────────
class MyApp extends StatelessWidget {
  const MyApp({super.key});
  @override
  Widget build(BuildContext context) {
    return const MaterialApp(
      debugShowCheckedModeBanner: false,
      home: SplashScreen(),
    );
  }
}

// ─────────────────────────────────────────
//  SPLASH
// ─────────────────────────────────────────
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});
  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  @override
  void initState() {
    super.initState();
    Future.delayed(const Duration(seconds: 3), () async {
      final prefs = await SharedPreferences.getInstance();
      final role = prefs.getString("role");
      if (!mounted) return;
      if (role == "admin") {
        Navigator.pushReplacement(
            context, MaterialPageRoute(builder: (_) => const AdminDashboard()));
      } else if (role == "user") {
        Navigator.pushReplacement(
            context, MaterialPageRoute(builder: (_) => const HomeScreen()));
      } else {
        Navigator.pushReplacement(
            context, MaterialPageRoute(builder: (_) => const LoginScreen()));
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        width: double.infinity,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [Color(0xFF1E3C72), Color(0xFF2A5298)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Image.asset("assets/images/logo.png", height: 140),
            const SizedBox(height: 20),
            const Text("Rapid Crisis Response",
                style: TextStyle(
                    color: Colors.white,
                    fontSize: 22,
                    fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            const Text("Saving lives faster",
                style: TextStyle(color: Colors.white70, fontSize: 16)),
          ],
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────
//  LOGIN
// ─────────────────────────────────────────
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});
  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final dbRef = FirebaseDatabase.instance.ref();
  String email = "", password = "";
  bool loading = false;

  Future<void> login() async {
    setState(() => loading = true);

    // ── Check admin first ──
    final adminSnap = await dbRef.child("admin").get();
    if (adminSnap.exists) {
      final adminData = Map<String, dynamic>.from(adminSnap.value as Map);
      if (adminData["email"] == email && adminData["password"] == password) {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString("role", "admin");
        await prefs.setString("user", email);
        if (!mounted) return;
        Navigator.pushReplacement(context,
            MaterialPageRoute(builder: (_) => const AdminDashboard()));
        return;
      }
    }

    // ── Check regular users ──
    final snap = await dbRef.child("users").get();
    if (snap.exists) {
      final data = Map<String, dynamic>.from(snap.value as Map);
      bool found = false;
      String contact = "", userId = "";
      data.forEach((key, value) {
        if (value["email"] == email && value["password"] == password) {
          found = true;
          userId = key;
          // contacts stored as list or legacy single string
          contact = value["emergencyContact"] ?? "";
        }
      });

      if (found) {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString("role", "user");
        await prefs.setString("user", email);
        await prefs.setString("userId", userId);
        await prefs.setString("contact", contact);
        if (!mounted) return;
        Navigator.pushReplacement(
            context, MaterialPageRoute(builder: (_) => const HomeScreen()));
        setState(() => loading = false);
        return;
      }
    }

    setState(() => loading = false);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Invalid credentials")));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.red,
        title: const Text("Login", style: TextStyle(color: Colors.white)),
      ),
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            TextField(
              decoration: const InputDecoration(
                  labelText: "Email", prefixIcon: Icon(Icons.email)),
              onChanged: (v) => email = v,
            ),
            const SizedBox(height: 12),
            TextField(
              decoration: const InputDecoration(
                  labelText: "Password", prefixIcon: Icon(Icons.lock)),
              obscureText: true,
              onChanged: (v) => password = v,
            ),
            const SizedBox(height: 24),
            loading
                ? const CircularProgressIndicator()
                : SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.red,
                          padding: const EdgeInsets.symmetric(vertical: 14)),
                      onPressed: login,
                      child: const Text("Login",
                          style: TextStyle(color: Colors.white, fontSize: 16)),
                    ),
                  ),
            TextButton(
              onPressed: () => Navigator.push(context,
                  MaterialPageRoute(builder: (_) => const SignupScreen())),
              child: const Text("Don't have an account? Sign up"),
            ),
          ],
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────
//  SIGNUP
// ─────────────────────────────────────────
class SignupScreen extends StatefulWidget {
  const SignupScreen({super.key});
  @override
  State<SignupScreen> createState() => _SignupScreenState();
}

class _SignupScreenState extends State<SignupScreen> {
  final dbRef = FirebaseDatabase.instance.ref();
  String name = "", email = "", password = "", mobile = "";

  // Multiple emergency contacts
  final List<Map<String, String>> contacts = [];
  final TextEditingController _contactNameCtrl = TextEditingController();
  final TextEditingController _contactNumberCtrl = TextEditingController();

  void addContact() {
    if (_contactNameCtrl.text.isEmpty || _contactNumberCtrl.text.isEmpty) return;
    setState(() {
      contacts.add({
        "name": _contactNameCtrl.text.trim(),
        "number": _contactNumberCtrl.text.trim(),
      });
      _contactNameCtrl.clear();
      _contactNumberCtrl.clear();
    });
  }

  Future<void> signup() async {
    if (name.isEmpty || email.isEmpty || password.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("Please fill all required fields")));
      return;
    }
    String id = DateTime.now().millisecondsSinceEpoch.toString();
    await dbRef.child("users/$id").set({
      "name": name,
      "email": email,
      "password": password,
      "mobile": mobile,
      "emergencyContacts": contacts,
      "createdAt": DateTime.now().millisecondsSinceEpoch,
    });
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString("role", "user");
    await prefs.setString("user", email);
    await prefs.setString("userId", id);
    if (!mounted) return;
    Navigator.pushReplacement(
        context, MaterialPageRoute(builder: (_) => const HomeScreen()));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.red,
        title: const Text("Create Account", style: TextStyle(color: Colors.white)),
        iconTheme: const IconThemeData(color: Colors.white),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text("Personal Info",
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
            const SizedBox(height: 8),
            TextField(
                onChanged: (v) => name = v,
                decoration: const InputDecoration(
                    labelText: "Full Name *", prefixIcon: Icon(Icons.person))),
            const SizedBox(height: 8),
            TextField(
                onChanged: (v) => email = v,
                decoration: const InputDecoration(
                    labelText: "Email *", prefixIcon: Icon(Icons.email))),
            const SizedBox(height: 8),
            TextField(
                onChanged: (v) => password = v,
                obscureText: true,
                decoration: const InputDecoration(
                    labelText: "Password *", prefixIcon: Icon(Icons.lock))),
            const SizedBox(height: 8),
            TextField(
                onChanged: (v) => mobile = v,
                decoration: const InputDecoration(
                    labelText: "Mobile Number",
                    prefixIcon: Icon(Icons.phone))),
            const SizedBox(height: 20),
            const Text("Emergency Contacts",
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _contactNameCtrl,
                    decoration:
                        const InputDecoration(labelText: "Contact Name"),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    controller: _contactNumberCtrl,
                    keyboardType: TextInputType.phone,
                    decoration:
                        const InputDecoration(labelText: "Phone (with country code)"),
                  ),
                ),
                IconButton(
                  onPressed: addContact,
                  icon: const Icon(Icons.add_circle, color: Colors.red, size: 32),
                ),
              ],
            ),
            const SizedBox(height: 8),
            ...contacts.map((c) => ListTile(
                  dense: true,
                  leading: const Icon(Icons.person, color: Colors.red),
                  title: Text(c["name"] ?? ""),
                  subtitle: Text(c["number"] ?? ""),
                  trailing: IconButton(
                    icon: const Icon(Icons.delete, color: Colors.grey),
                    onPressed: () => setState(() => contacts.remove(c)),
                  ),
                )),
            const SizedBox(height: 24),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.red,
                    padding: const EdgeInsets.symmetric(vertical: 14)),
                onPressed: signup,
                child: const Text("Create Account",
                    style: TextStyle(color: Colors.white, fontSize: 16)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────
//  HOME (USER SOS SCREEN)
// ─────────────────────────────────────────
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen>
    with SingleTickerProviderStateMixin {
  final dbRef = FirebaseDatabase.instance.ref();
  String emergencyType = "Road Accident";
  late AnimationController _controller;
  late Animation<double> _animation;
  bool _sosSent = false;
  String? _activeSessionId;

  @override
  void initState() {
    super.initState();
    _controller =
        AnimationController(vsync: this, duration: const Duration(seconds: 2))
          ..repeat();
    _animation = Tween<double>(begin: 0.8, end: 2.2)
        .animate(CurvedAnimation(parent: _controller, curve: Curves.easeOut));
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> logout() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.clear();
    if (!mounted) return;
    Navigator.pushAndRemoveUntil(context,
        MaterialPageRoute(builder: (_) => const LoginScreen()), (r) => false);
  }

  Future<bool> checkPermission() async {
    LocationPermission p = await Geolocator.requestPermission();
    return !(p == LocationPermission.denied ||
        p == LocationPermission.deniedForever);
  }

  Future<String> startTracking(String id, String victimEmail) async {
    if (!await checkPermission()) return id;
    Position pos = await Geolocator.getCurrentPosition();
    await dbRef.child("sessions/$id").set({
      "lat": pos.latitude,
      "lng": pos.longitude,
      "type": emergencyType,
      "time": DateTime.now().millisecondsSinceEpoch,
      "victimEmail": victimEmail,
      "status": "active",
    });
    Geolocator.getPositionStream().listen((p) {
      dbRef.child("sessions/$id").update({
        "lat": p.latitude,
        "lng": p.longitude,
        "time": DateTime.now().millisecondsSinceEpoch,
      });
    });
    return id;
  }

  Future<void> sendSOS() async {
    final prefs = await SharedPreferences.getInstance();
    final email = prefs.getString("user") ?? "";
    final userId = prefs.getString("userId") ?? "";

    // Load contacts from Firebase
    final snap = await dbRef.child("users/$userId/emergencyContacts").get();
    List<Map<String, String>> contacts = [];
    if (snap.exists && snap.value != null) {
      final raw = snap.value;
      if (raw is List) {
        for (var c in raw) {
          if (c != null) {
            contacts.add({
              "name": c["name"]?.toString() ?? "",
              "number": c["number"]?.toString() ?? "",
            });
          }
        }
      } else if (raw is Map) {
        // Firebase converts Dart List to Map with numeric keys
        raw.forEach((key, value) {
          if (value != null) {
            contacts.add({
              "name": value["name"]?.toString() ?? "",
              "number": value["number"]?.toString() ?? "",
            });
          }
        });
      }
    }

    if (contacts.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("No emergency contacts saved. Please add contacts in your profile.")));
      return;
    }

    String id = DateTime.now().millisecondsSinceEpoch.toString();
    await startTracking(id, email);
    setState(() {
      _sosSent = true;
      _activeSessionId = id;
    });

    String link = "https://rapid-crisis-response-831d3.web.app/track.html?sessionId=$id";
    String message = "🚨 EMERGENCY: $emergencyType\nI need help! Track me live:\n$link";

    // Send WhatsApp + SMS FIRST before calling 112
    for (final contact in contacts) {
      String raw = (contact["number"] ?? "").trim();
      if (raw.isEmpty) continue;

      // Step 1 — strip every non-digit character
      String digits = raw.replaceAll(RegExp(r'[^\d]'), '');

      // Step 2 — normalise to international format (India = 91)
      if (digits.startsWith('0')) {
        // 0XXXXXXXXXX → 91XXXXXXXXXX
        digits = '91' + digits.substring(1);
      } else if (digits.length == 10) {
        // 10-digit Indian mobile → add 91
        digits = '91' + digits;
      } else if (digits.startsWith('91') && digits.length == 12) {
        // already correct
      }
      // Any other format (already has country code) — keep as-is

      // WhatsApp FIRST — before SMS so it has time to load
      // wa.me requires digits only, no +
      final waUri = Uri.parse(
          "https://wa.me/$digits?text=${Uri.encodeComponent(message)}");
      await launchUrl(waUri, mode: LaunchMode.externalApplication);

      // Wait for WhatsApp to fully load before next action
      await Future.delayed(const Duration(seconds: 3));

      // SMS after WhatsApp
      final smsUri = Uri.parse(
          "sms:+$digits?body=${Uri.encodeComponent(message)}");
      if (await canLaunchUrl(smsUri)) {
        await launchUrl(smsUri, mode: LaunchMode.externalApplication);
        await Future.delayed(const Duration(seconds: 2));
      }
    }

    // Call 112 LAST so it doesn't block WhatsApp/SMS
    await launchUrl(
      Uri(scheme: 'tel', path: '112'),
      mode: LaunchMode.externalApplication,
    );
  }

  Future<void> cancelSOS() async {
    if (_activeSessionId == null) return;
    await dbRef
        .child("sessions/$_activeSessionId")
        .update({"status": "cancelled"});
    setState(() {
      _sosSent = false;
      _activeSessionId = null;
    });
  }

  Widget buildTypeButton(String type, IconData icon) {
    bool selected = emergencyType == type;
    return GestureDetector(
      onTap: () => setState(() => emergencyType = type),
      child: Container(
        margin: const EdgeInsets.all(6),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: selected ? Colors.red : Colors.grey[200],
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: selected ? Colors.white : Colors.black),
            const SizedBox(width: 8),
            Text(type,
                style: TextStyle(
                    color: selected ? Colors.white : Colors.black)),
          ],
        ),
      ),
    );
  }

  Widget buildSOSButton() {
    return Center(
      child: Stack(
        alignment: Alignment.center,
        children: [
          AnimatedBuilder(
            animation: _controller,
            builder: (_, __) => Container(
              width: 180 * _animation.value,
              height: 180 * _animation.value,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.red.withOpacity(0.15 / _animation.value),
              ),
            ),
          ),
          AnimatedBuilder(
            animation: _controller,
            builder: (_, __) => Container(
              width: 140 * _animation.value,
              height: 140 * _animation.value,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.red.withOpacity(0.25 / _animation.value),
              ),
            ),
          ),
          GestureDetector(
            onTap: _sosSent ? null : sendSOS,
            child: Container(
              width: 170,
              height: 170,
              decoration: BoxDecoration(
                color: _sosSent ? Colors.grey : Colors.red,
                shape: BoxShape.circle,
                boxShadow: const [
                  BoxShadow(
                      color: Colors.redAccent,
                      blurRadius: 25,
                      spreadRadius: 5)
                ],
              ),
              child: Center(
                child: Text(
                  _sosSent ? "SENT" : "SOS",
                  style: const TextStyle(
                      fontSize: 40,
                      color: Colors.white,
                      fontWeight: FontWeight.bold),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.red,
        title: const Text("Emergency Dashboard",
            style: TextStyle(color: Colors.white)),
        actions: [
          IconButton(
            onPressed: () => Navigator.push(context,
                MaterialPageRoute(builder: (_) => const ProfileScreen())),
            icon: const Icon(Icons.person, color: Colors.white),
            tooltip: "Profile",
          ),
          IconButton(
            onPressed: logout,
            icon: const Icon(Icons.logout, color: Colors.white),
          ),
        ],
      ),
      body: SingleChildScrollView(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            minHeight: MediaQuery.of(context).size.height -
                AppBar().preferredSize.height -
                MediaQuery.of(context).padding.top,
          ),
          child: IntrinsicHeight(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Spacer(),
                if (_sosSent) ...[
                  const Text("🚨 SOS Sent! Help is on the way.",
                      style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: Colors.red)),
                  const SizedBox(height: 12),
                  ElevatedButton.icon(
                    onPressed: cancelSOS,
                    icon: const Icon(Icons.cancel),
                    label: const Text("Cancel SOS"),
                    style:
                        ElevatedButton.styleFrom(backgroundColor: Colors.grey),
                  ),
                  const SizedBox(height: 20),
                ],
                buildSOSButton(),
                const SizedBox(height: 30),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Wrap(
                    spacing: 12,
                    runSpacing: 12,
                    alignment: WrapAlignment.center,
                    children: [
                      buildTypeButton("Road Accident", Icons.car_crash),
                      buildTypeButton("Fire", Icons.local_fire_department),
                      buildTypeButton("Medical", Icons.local_hospital),
                      buildTypeButton("Construction", Icons.construction),
                      buildTypeButton("Crime", Icons.warning),
                    ],
                  ),
                ),
                const Spacer(),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────
//  PROFILE SCREEN (User — view/edit contacts)
// ─────────────────────────────────────────
class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});
  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final dbRef = FirebaseDatabase.instance.ref();
  List<Map<String, String>> contacts = [];
  String name = "", email = "", mobile = "";
  bool loading = true;

  final TextEditingController _nameCtrl = TextEditingController();
  final TextEditingController _numCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    loadProfile();
  }

  Future<void> loadProfile() async {
    final prefs = await SharedPreferences.getInstance();
    final userId = prefs.getString("userId") ?? "";
    final snap = await dbRef.child("users/$userId").get();
    if (snap.exists) {
      final data = Map<String, dynamic>.from(snap.value as Map);
      name = data["name"] ?? "";
      email = data["email"] ?? "";
      mobile = data["mobile"] ?? "";
      final raw = data["emergencyContacts"];
      if (raw is List) {
        contacts = raw
            .where((c) => c != null)
            .map<Map<String, String>>((c) => {
                  "name": c["name"]?.toString() ?? "",
                  "number": c["number"]?.toString() ?? "",
                })
            .toList();
      } else if (raw is Map) {
        // Firebase converts Dart List to Map with numeric keys
        raw.forEach((key, value) {
          if (value != null) {
            contacts.add({
              "name": value["name"]?.toString() ?? "",
              "number": value["number"]?.toString() ?? "",
            });
          }
        });
      }
    }
    setState(() => loading = false);
  }

  Future<void> saveContacts() async {
    final prefs = await SharedPreferences.getInstance();
    final userId = prefs.getString("userId") ?? "";
    await dbRef.child("users/$userId").update({"emergencyContacts": contacts});
    ScaffoldMessenger.of(context)
        .showSnackBar(const SnackBar(content: Text("Contacts saved!")));
  }

  void addContact() {
    if (_nameCtrl.text.isEmpty || _numCtrl.text.isEmpty) return;
    setState(() {
      contacts.add({"name": _nameCtrl.text.trim(), "number": _numCtrl.text.trim()});
      _nameCtrl.clear();
      _numCtrl.clear();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.red,
        title: const Text("My Profile", style: TextStyle(color: Colors.white)),
        iconTheme: const IconThemeData(color: Colors.white),
        actions: [
          TextButton(
              onPressed: saveContacts,
              child: const Text("Save", style: TextStyle(color: Colors.white)))
        ],
      ),
      body: loading
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ListTile(
                    leading: const Icon(Icons.person, color: Colors.red),
                    title: Text(name,
                        style: const TextStyle(fontWeight: FontWeight.bold)),
                    subtitle: Text(email),
                  ),
                  ListTile(
                    leading: const Icon(Icons.phone, color: Colors.red),
                    title: Text(mobile.isEmpty ? "No mobile saved" : mobile),
                  ),
                  const Divider(),
                  const Text("Emergency Contacts",
                      style:
                          TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                          child: TextField(
                              controller: _nameCtrl,
                              decoration:
                                  const InputDecoration(labelText: "Name"))),
                      const SizedBox(width: 8),
                      Expanded(
                          child: TextField(
                              controller: _numCtrl,
                              keyboardType: TextInputType.phone,
                              decoration: const InputDecoration(
                                  labelText: "Number"))),
                      IconButton(
                          onPressed: addContact,
                          icon: const Icon(Icons.add_circle,
                              color: Colors.red, size: 32)),
                    ],
                  ),
                  const SizedBox(height: 8),
                  ...contacts.map((c) => Card(
                        child: ListTile(
                          leading:
                              const Icon(Icons.contact_phone, color: Colors.red),
                          title: Text(c["name"] ?? ""),
                          subtitle: Text(c["number"] ?? ""),
                          trailing: IconButton(
                            icon: const Icon(Icons.delete, color: Colors.grey),
                            onPressed: () =>
                                setState(() => contacts.remove(c)),
                          ),
                        ),
                      )),
                ],
              ),
            ),
    );
  }
}

// ─────────────────────────────────────────
//  ADMIN DASHBOARD
// ─────────────────────────────────────────
class AdminDashboard extends StatefulWidget {
  const AdminDashboard({super.key});
  @override
  State<AdminDashboard> createState() => _AdminDashboardState();
}

class _AdminDashboardState extends State<AdminDashboard>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final dbRef = FirebaseDatabase.instance.ref();

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 4, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> logout() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.clear();
    if (!mounted) return;
    Navigator.pushAndRemoveUntil(context,
        MaterialPageRoute(builder: (_) => const LoginScreen()), (r) => false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.red,
        title: const Text("Admin Dashboard",
            style: TextStyle(color: Colors.white)),
        actions: [
          IconButton(
              onPressed: logout,
              icon: const Icon(Icons.logout, color: Colors.white))
        ],
        bottom: TabBar(
          controller: _tabController,
          indicatorColor: Colors.white,
          labelColor: Colors.white,
          unselectedLabelColor: Colors.white60,
          tabs: const [
            Tab(icon: Icon(Icons.bar_chart), text: "Stats"),
            Tab(icon: Icon(Icons.warning_amber), text: "Active"),
            Tab(icon: Icon(Icons.check_circle), text: "Resolved"),
            Tab(icon: Icon(Icons.people), text: "Users"),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: const [
          AdminStatsTab(),
          AdminSessionsTab(statusFilter: "active"),
          AdminSessionsTab(statusFilter: "resolved"),
          AdminUsersTab(),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────
//  ADMIN — STATS TAB
// ─────────────────────────────────────────
class AdminStatsTab extends StatelessWidget {
  const AdminStatsTab({super.key});

  @override
  Widget build(BuildContext context) {
    final dbRef = FirebaseDatabase.instance.ref();
    return StreamBuilder(
      stream: dbRef.child("sessions").onValue,
      builder: (context, snapshot) {
        if (!snapshot.hasData || snapshot.data?.snapshot.value == null) {
          return const Center(child: Text("No data yet"));
        }
        final data = Map<String, dynamic>.from(
            snapshot.data!.snapshot.value as Map);

        int total = data.length;
        int active = 0, resolved = 0, cancelled = 0;
        Map<String, int> byType = {};

        data.forEach((key, value) {
          final s = Map<String, dynamic>.from(value as Map);
          final status = s["status"] ?? "active";
          final type = s["type"] ?? "Unknown";
          if (status == "active") active++;
          else if (status == "resolved") resolved++;
          else if (status == "cancelled") cancelled++;
          byType[type] = (byType[type] ?? 0) + 1;
        });

        return SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text("Overview",
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
              const SizedBox(height: 12),
              GridView.count(
                crossAxisCount: 2,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                crossAxisSpacing: 12,
                mainAxisSpacing: 12,
                childAspectRatio: 1.2,
                children: [
                  _StatCard("Total SOS", "$total", Colors.blue, Icons.crisis_alert),
                  _StatCard("Active", "$active", Colors.red, Icons.warning),
                  _StatCard("Resolved", "$resolved", Colors.green, Icons.check_circle),
                  _StatCard("Cancelled", "$cancelled", Colors.grey, Icons.cancel),
                ],
              ),
              const SizedBox(height: 24),
              const Text("By Emergency Type",
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
              const SizedBox(height: 12),
              ...byType.entries.map((e) => _TypeBar(e.key, e.value, total)),
            ],
          ),
        );
      },
    );
  }
}

class _StatCard extends StatelessWidget {
  final String label, value;
  final Color color;
  final IconData icon;
  const _StatCard(this.label, this.value, this.color, this.icon);
  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withOpacity(0.3)),
      ),
      padding: const EdgeInsets.all(12),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: color, size: 26),
          const SizedBox(height: 4),
          Text(value,
              style: TextStyle(
                  fontSize: 22, fontWeight: FontWeight.bold, color: color)),
          Text(label, style: const TextStyle(fontSize: 11)),
        ],
      ),
    );
  }
}

class _TypeBar extends StatelessWidget {
  final String type;
  final int count, total;
  const _TypeBar(this.type, this.count, this.total);
  @override
  Widget build(BuildContext context) {
    double pct = total == 0 ? 0 : count / total;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(type, style: const TextStyle(fontWeight: FontWeight.w500)),
              Text("$count"),
            ],
          ),
          const SizedBox(height: 4),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: pct,
              backgroundColor: Colors.grey[200],
              color: Colors.red,
              minHeight: 8,
            ),
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────
//  ADMIN — SESSIONS TAB (active / resolved)
// ─────────────────────────────────────────
class AdminSessionsTab extends StatelessWidget {
  final String statusFilter;
  const AdminSessionsTab({super.key, required this.statusFilter});

  @override
  Widget build(BuildContext context) {
    final dbRef = FirebaseDatabase.instance.ref();
    return StreamBuilder(
      stream: dbRef.child("sessions").onValue,
      builder: (context, snapshot) {
        if (!snapshot.hasData || snapshot.data?.snapshot.value == null) {
          return Center(child: Text("No $statusFilter sessions"));
        }
        final data = Map<String, dynamic>.from(
            snapshot.data!.snapshot.value as Map);

        final filtered = data.entries
            .where((e) {
              final s = Map<String, dynamic>.from(e.value as Map);
              return (s["status"] ?? "active") == statusFilter;
            })
            .toList()
          ..sort((a, b) {
            final ta = (Map<String, dynamic>.from(a.value as Map))["time"] ?? 0;
            final tb = (Map<String, dynamic>.from(b.value as Map))["time"] ?? 0;
            return tb.compareTo(ta);
          });

        if (filtered.isEmpty) {
          return Center(child: Text("No $statusFilter sessions"));
        }

        return ListView.builder(
          itemCount: filtered.length,
          itemBuilder: (context, index) {
            final sessionId = filtered[index].key;
            final session =
                Map<String, dynamic>.from(filtered[index].value as Map);
            final type = session["type"] ?? "Unknown";
            final lat = (session["lat"] as num?)?.toStringAsFixed(5) ?? "--";
            final lng = (session["lng"] as num?)?.toStringAsFixed(5) ?? "--";
            final victim = session["victimEmail"] ?? "Unknown";
            final time = session["time"] != null
                ? DateTime.fromMillisecondsSinceEpoch(session["time"] as int)
                    .toString()
                    .substring(0, 16)
                : "--";
            final hasRescuer = session["rescuer"] != null;

            return Card(
              margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              child: ListTile(
                leading: CircleAvatar(
                  backgroundColor:
                      statusFilter == "active" ? Colors.red : Colors.green,
                  child: Icon(
                    statusFilter == "active"
                        ? Icons.warning
                        : Icons.check_circle,
                    color: Colors.white,
                  ),
                ),
                title: Text("$type",
                    style: const TextStyle(fontWeight: FontWeight.bold)),
                subtitle: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text("Victim: $victim"),
                    Text("Lat: $lat  Lng: $lng"),
                    Text("Time: $time"),
                    if (hasRescuer)
                      const Text("✅ Rescuer assigned",
                          style: TextStyle(color: Colors.green)),
                  ],
                ),
                isThreeLine: true,
                trailing: PopupMenuButton<String>(
                  onSelected: (val) async {
                    await dbRef
                        .child("sessions/$sessionId")
                        .update({"status": val});
                  },
                  itemBuilder: (_) => [
                    if (statusFilter != "active")
                      const PopupMenuItem(
                          value: "active", child: Text("Mark Active")),
                    if (statusFilter != "resolved")
                      const PopupMenuItem(
                          value: "resolved", child: Text("Mark Resolved")),
                    const PopupMenuItem(
                        value: "cancelled", child: Text("Cancel Session")),
                  ],
                ),
                onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                        builder: (_) =>
                            AdminSessionDetailScreen(sessionId: sessionId))),
              ),
            );
          },
        );
      },
    );
  }
}

// ─────────────────────────────────────────
//  ADMIN — SESSION DETAIL (MAP VIEW)
// ─────────────────────────────────────────
class AdminSessionDetailScreen extends StatefulWidget {
  final String sessionId;
  const AdminSessionDetailScreen({super.key, required this.sessionId});
  @override
  State<AdminSessionDetailScreen> createState() =>
      _AdminSessionDetailScreenState();
}

class _AdminSessionDetailScreenState extends State<AdminSessionDetailScreen> {
  final dbRef = FirebaseDatabase.instance.ref();
  final MapController _mapController = MapController();
  LatLng? victimPosition;
  LatLng? rescuerPosition;
  String status = "active";
  String type = "";
  double? distanceMeters;

  String get distanceLabel {
    if (rescuerPosition == null) return "No rescuer yet";
    if (distanceMeters == null) return "Calculating...";
    if (distanceMeters! < 1000) {
      return "${distanceMeters!.toStringAsFixed(0)} m away";
    }
    return "${(distanceMeters! / 1000).toStringAsFixed(2)} km away";
  }

  void _updateDistance() {
    if (victimPosition == null || rescuerPosition == null) return;
    final dist = const Distance();
    setState(() {
      distanceMeters = dist.as(
        LengthUnit.Meter,
        rescuerPosition!,
        victimPosition!,
      );
    });
  }

  @override
  void initState() {
    super.initState();
    dbRef.child("sessions/${widget.sessionId}").onValue.listen((event) {
      if (!event.snapshot.exists) return;
      final data = Map<String, dynamic>.from(event.snapshot.value as Map);

      LatLng? newVictim;
      LatLng? newRescuer;

      if (data["lat"] != null && data["lng"] != null) {
        newVictim = LatLng(
            (data["lat"] as num).toDouble(), (data["lng"] as num).toDouble());
      }
      if (data["rescuer"] != null) {
        final r = Map<String, dynamic>.from(data["rescuer"] as Map);
        newRescuer = LatLng(
            (r["lat"] as num).toDouble(), (r["lng"] as num).toDouble());
      }

      setState(() {
        type = data["type"] ?? "";
        status = data["status"] ?? "active";
        if (newVictim != null) victimPosition = newVictim;
        if (newRescuer != null) rescuerPosition = newRescuer;
      });

      // Update distance after setState settles
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _updateDistance();
        if (victimPosition != null) {
          _mapController.move(victimPosition!, _mapController.camera.zoom);
        }
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.red,
        iconTheme: const IconThemeData(color: Colors.white),
        title: Text("Session: $type",
            style: const TextStyle(color: Colors.white)),
        actions: [
          PopupMenuButton<String>(
            onSelected: (val) async {
              await dbRef
                  .child("sessions/${widget.sessionId}")
                  .update({"status": val});
            },
            itemBuilder: (_) => [
              if (status != "active")
                const PopupMenuItem(value: "active", child: Text("Mark Active")),
              if (status != "resolved")
                const PopupMenuItem(
                    value: "resolved", child: Text("Mark Resolved")),
              const PopupMenuItem(
                  value: "cancelled", child: Text("Cancel Session")),
            ],
          )
        ],
      ),
      body: victimPosition == null
          ? const Center(child: CircularProgressIndicator())
          : FlutterMap(
              mapController: _mapController,
              options: MapOptions(
                  initialCenter: victimPosition!, initialZoom: 15),
              children: [
                TileLayer(
                  urlTemplate:
                      "https://tile.openstreetmap.org/{z}/{x}/{y}.png",
                  userAgentPackageName: "com.yourapp.rapidcrisis",
                ),
                if (rescuerPosition != null)
                  PolylineLayer(polylines: [
                    Polyline(
                        points: [rescuerPosition!, victimPosition!],
                        strokeWidth: 3,
                        color: Colors.blueAccent)
                  ]),
                MarkerLayer(markers: [
                  if (victimPosition != null)
                    Marker(
                      point: victimPosition!,
                      width: 60,
                      height: 60,
                      child: Column(children: const [
                        Icon(Icons.location_pin, color: Colors.red, size: 36),
                        Text("Victim",
                            style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                                color: Colors.red)),
                      ]),
                    ),
                  if (rescuerPosition != null)
                    Marker(
                      point: rescuerPosition!,
                      width: 60,
                      height: 60,
                      child: Column(children: const [
                        Icon(Icons.directions_run,
                            color: Colors.blue, size: 36),
                        Text("Rescuer",
                            style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                                color: Colors.blue)),
                      ]),
                    ),
                ]),
              ],
            ),
      bottomNavigationBar: Container(
        color: Colors.white,
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceAround,
          children: [
            // Victim coords
            Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.location_pin, color: Colors.red),
                const Text("Victim", style: TextStyle(fontSize: 12)),
                Text(
                  victimPosition != null
                      ? "${victimPosition!.latitude.toStringAsFixed(5)},\n${victimPosition!.longitude.toStringAsFixed(5)}"
                      : "--",
                  style: const TextStyle(fontSize: 11),
                  textAlign: TextAlign.center,
                ),
              ],
            ),
            // Distance + status
            Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.social_distance,
                    color: Colors.orange, size: 28),
                Text(
                  distanceLabel,
                  style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 13,
                      color: Colors.red),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 4),
                Chip(
                  label: Text(status.toUpperCase(),
                      style: const TextStyle(fontSize: 11)),
                  backgroundColor: status == "active"
                      ? Colors.red[100]
                      : status == "resolved"
                          ? Colors.green[100]
                          : Colors.grey[200],
                  padding: EdgeInsets.zero,
                ),
              ],
            ),
            // Rescuer coords
            Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.directions_run, color: Colors.blue),
                const Text("Rescuer", style: TextStyle(fontSize: 12)),
                Text(
                  rescuerPosition != null
                      ? "${rescuerPosition!.latitude.toStringAsFixed(5)},\n${rescuerPosition!.longitude.toStringAsFixed(5)}"
                      : "No rescuer yet",
                  style: const TextStyle(fontSize: 11),
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────
//  ADMIN — USERS TAB
// ─────────────────────────────────────────
class AdminUsersTab extends StatelessWidget {
  const AdminUsersTab({super.key});

  @override
  Widget build(BuildContext context) {
    final dbRef = FirebaseDatabase.instance.ref();
    return StreamBuilder(
      stream: dbRef.child("users").onValue,
      builder: (context, snapshot) {
        if (!snapshot.hasData || snapshot.data?.snapshot.value == null) {
          return const Center(child: Text("No users yet"));
        }
        final data = Map<String, dynamic>.from(
            snapshot.data!.snapshot.value as Map);
        final users = data.entries.toList();

        return ListView.builder(
          itemCount: users.length,
          itemBuilder: (context, index) {
            final user =
                Map<String, dynamic>.from(users[index].value as Map);
            final name = user["name"] ?? "Unknown";
            final email = user["email"] ?? "";
            final mobile = user["mobile"] ?? "N/A";
            final raw = user["emergencyContacts"];
            int contactCount = 0;
            if (raw is List) {
              contactCount = raw.where((c) => c != null).length;
            } else if (raw is Map) {
              contactCount = raw.length;
            }

            return Card(
              margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              child: ListTile(
                leading: CircleAvatar(
                  backgroundColor: Colors.red,
                  child: Text(name.isNotEmpty ? name[0].toUpperCase() : "?",
                      style: const TextStyle(color: Colors.white)),
                ),
                title: Text(name,
                    style: const TextStyle(fontWeight: FontWeight.bold)),
                subtitle: Text("$email\n📱 $mobile  |  👥 $contactCount contacts"),
                isThreeLine: true,
              ),
            );
          },
        );
      },
    );
  }
}
