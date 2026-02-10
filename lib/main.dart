import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:flutter_animate/flutter_animate.dart';

// --- MAIN ENTRY ---
void main() {
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: Brightness.light,
    systemNavigationBarColor: Colors.transparent,
  ));
  runApp(
    MultiProvider(
      providers: [ChangeNotifierProvider(create: (_) => AppState())],
      child: const UIUNexusApp(),
    ),
  );
}

// --- 1. THEME CONFIGURATION ---
class AppTheme {
  static const orange = Color(0xFFF26522);
  static const cyan = Color(0xFF22D3EE);
  static const green = Color(0xFF10B981);
  static const purple = Color(0xFFD946EF);
  static const red = Color(0xFFEF4444);

  static const bgDark = Color(0xFF050505);
  static const cardDark = Color(0xB3141417);
  static const textMainDark = Color(0xFFE2E8F0);

  static const bgLight = Color(0xFFF3F4F6);
  static const cardLight = Color(0xFFFFFFFF);
  static const textMainLight = Color(0xFF111827);
}

// --- 2. APP LOGIC ---
class AppState extends ChangeNotifier {
  bool isDarkMode = true;
  Color primary = AppTheme.orange;

  void toggleTheme() { isDarkMode = !isDarkMode; notifyListeners(); }
  void setPrimary(Color c) { primary = c; notifyListeners(); }

  // Dashboard Data
  double completedCredits = 0;
  double currentCGPA = 0;
  List<Course> courses = [Course(id: 1)];

  // Results
  double projectedCGPA = 0.00;
  double semesterGPA = 0.00;
  double totalCredits = 0;

  // Target Logic
  double targetDegreeCr = 0;
  double targetCGPA = 0;
  String targetMessage = "";

  // Fees Logic
  double feeRate = 6500;
  double feeNewCr = 0;
  double feeRetakeCr = 0;
  // Merged Waiver/Scholarship as they are usually mutually exclusive in UIU
  double applicableWaiverPct = 0;

  double feeTotal = 0;
  double feeTuition = 0, feeWaiver = 0, feeRetake = 0;
  double inst1 = 0, inst2 = 0, inst3 = 0;

  void addCourse({bool isRetake = false}) {
    courses.add(Course(id: DateTime.now().millisecondsSinceEpoch, isRetake: isRetake));
    calcCGPA();
    notifyListeners();
  }

  void removeCourse(int id) {
    courses.removeWhere((c) => c.id == id);
    calcCGPA();
    notifyListeners();
  }

  void updateCourse(int id, {double? cr, double? gr, double? oldGr}) {
    int idx = courses.indexWhere((c) => c.id == id);
    if(idx != -1) {
      if(cr != null) courses[idx].credit = cr;
      if(gr != null) courses[idx].grade = gr;
      if(oldGr != null) courses[idx].oldGrade = oldGr;
      calcCGPA();
      notifyListeners();
    }
  }

  void updateInput(String cr, String gpa) {
    completedCredits = double.tryParse(cr) ?? 0;
    currentCGPA = double.tryParse(gpa) ?? 0;
    calcCGPA();
    notifyListeners();
  }

  void calcCGPA() {
    double prevCr = completedCredits;
    double prevGPA = currentCGPA;
    double totalPoints = prevCr * prevGPA;
    double totalCr = prevCr;
    double semPoints = 0;
    double semCr = 0;

    for (var c in courses) {
      if(c.grade != null) {
        semPoints += (c.credit * c.grade!);
        semCr += c.credit;
        if(c.isRetake) {
          totalPoints -= (c.credit * c.oldGrade);
        } else {
          totalCr += c.credit;
        }
      }
    }
    totalPoints += semPoints;
    projectedCGPA = totalCr > 0 ? (totalPoints / totalCr) : 0.0;
    semesterGPA = semCr > 0 ? (semPoints / semCr) : 0.0;
    totalCredits = totalCr;
    notifyListeners();
  }

  void calcTarget() {
    if(targetCGPA == 0 || targetDegreeCr == 0) {
      targetMessage = "MISSING INPUT";
    } else {
      double remaining = targetDegreeCr - totalCredits;
      if(remaining <= 0) {
        targetMessage = "DEGREE COMPLETED!";
      } else {
        double needed = (targetDegreeCr * targetCGPA) - (totalCredits * projectedCGPA);
        double reqAvg = needed / remaining;
        if(reqAvg > 4.00) targetMessage = "⚠️ IMPOSSIBLE: Need ${reqAvg.toStringAsFixed(2)}";
        else if (reqAvg <= 0) targetMessage = "ALREADY SECURED!";
        else targetMessage = "REQ AVG: ${reqAvg.toStringAsFixed(2)} / REM ${remaining} CR";
      }
    }
    notifyListeners();
  }

  void calcFees() {
    double tuition = feeNewCr * feeRate;
    double waiverAmount = tuition * (applicableWaiverPct / 100);
    double payableTuition = tuition - waiverAmount;

    // UIU Retake Policy: 50% of course fee (Usually)
    // Assuming retake credits are charged at full rate then discounted, or flat rate.
    // Implementing standard calculation: Retake Cost = Credit * Rate * 0.5 (50% waiver on retake is common)
    // Adjust logic if needed. Here assuming 50% cost for retakes.
    double retakeCost = feeRetakeCr * feeRate;

    feeTotal = payableTuition + retakeCost + 5000; // + Registration Fee
    feeTuition = tuition;
    feeWaiver = waiverAmount;
    feeRetake = retakeCost;

    inst1 = (feeTotal * 0.4).roundToDouble();
    inst2 = (feeTotal * 0.3).roundToDouble();
    inst3 = feeTotal - inst1 - inst2;
    notifyListeners();
  }
}

class Course {
  int id;
  double credit;
  double? grade;
  bool isRetake;
  double oldGrade;
  Course({required this.id, this.credit = 3.0, this.grade, this.isRetake = false, this.oldGrade = 0.0});
}

// --- 3. UI COMPONENTS ---

class UIUNexusApp extends StatelessWidget {
  const UIUNexusApp({super.key});
  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    return MaterialApp(
      title: 'UIU Nexus',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        scaffoldBackgroundColor: s.isDarkMode ? AppTheme.bgDark : AppTheme.bgLight,
        brightness: s.isDarkMode ? Brightness.dark : Brightness.light,
        textTheme: GoogleFonts.rajdhaniTextTheme(Theme.of(context).textTheme).apply(
          bodyColor: s.isDarkMode ? AppTheme.textMainDark : AppTheme.textMainLight,
          displayColor: s.isDarkMode ? AppTheme.textMainDark : AppTheme.textMainLight,
        ),
      ),
      home: const HomeScreen(),
    );
  }
}

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with SingleTickerProviderStateMixin {
  late TabController _tabCtrl;
  @override
  void initState() { super.initState(); _tabCtrl = TabController(length: 3, vsync: this); }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final isDesktop = MediaQuery.of(context).size.width > 900;

    return Scaffold(
      extendBody: true,
      body: Stack(
        children: [
          const AnimatedBackground(),

          SafeArea(
            child: Column(
              children: [
                _buildHeader(s, isDesktop),

                Expanded(
                  child: Padding(
                    padding: EdgeInsets.symmetric(horizontal: isDesktop ? 40 : 16),
                    child: Column(
                      children: [
                        const SizedBox(height: 10),
                        _buildHeroTitle(s, isDesktop),
                        const SizedBox(height: 20),

                        _buildNavTabs(s),
                        const SizedBox(height: 20),

                        Expanded(
                          child: TabBarView(
                            controller: _tabCtrl,
                            physics: const BouncingScrollPhysics(),
                            children: [
                              DashboardTab(isDesktop: isDesktop),
                              FinanceTab(isDesktop: isDesktop),
                              const PortalTab(),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                _buildFooter(s),
              ],
            ),
          )
        ],
      ),
    );
  }

  Widget _buildHeader(AppState s, bool isDesktop) {
    return ClipRect(
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
          decoration: BoxDecoration(
            color: (s.isDarkMode ? AppTheme.cardDark : Colors.white).withOpacity(0.7),
            border: Border(bottom: BorderSide(color: Colors.grey.withOpacity(0.1))),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(children: [
                Text("UIU NEXUS", style: GoogleFonts.orbitron(color: s.primary, fontWeight: FontWeight.w700, letterSpacing: 2, fontSize: 12)),
                if(isDesktop) Text(" | SYSTEM V6.0", style: GoogleFonts.orbitron(color: Colors.grey, fontSize: 12, letterSpacing: 2, fontWeight: FontWeight.bold)),
              ]),
              Row(children: [
                _ColorDot(AppTheme.orange), _ColorDot(AppTheme.cyan), _ColorDot(AppTheme.green),
                Container(width: 1, height: 16, color: Colors.grey.withOpacity(0.3), margin: const EdgeInsets.symmetric(horizontal: 12)),
                _ScaleButton(
                  onTap: s.toggleTheme,
                  child: Row(children: [
                    Icon(s.isDarkMode ? Icons.wb_sunny_rounded : Icons.dark_mode_rounded, size: 16),
                    const SizedBox(width: 6),
                    Text(s.isDarkMode ? "LIGHT" : "DARK", style: GoogleFonts.orbitron(fontSize: 10, fontWeight: FontWeight.bold))
                  ]),
                )
              ]),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeroTitle(AppState s, bool isDesktop) {
    return Column(
      children: [
        ShaderMask(
          shaderCallback: (bounds) => LinearGradient(colors: [s.isDarkMode ? Colors.white : Colors.black87, Colors.grey]).createShader(bounds),
          child: Text("UIU", style: GoogleFonts.orbitron(fontSize: isDesktop ? 72 : 48, fontWeight: FontWeight.w900, height: 1, color: Colors.white)),
        ).animate().fadeIn(duration: 600.ms).slideY(begin: -0.2, end: 0),

        ShaderMask(
          shaderCallback: (bounds) => LinearGradient(colors: [s.primary, AppTheme.purple]).createShader(bounds),
          child: Text("NEXUS", style: GoogleFonts.orbitron(
              fontSize: isDesktop ? 72 : 48, fontWeight: FontWeight.w900, height: 1, color: Colors.white,
              shadows: [Shadow(color: s.primary.withOpacity(0.6), blurRadius: 20)]
          )),
        ).animate().fadeIn(delay: 200.ms, duration: 600.ms).slideY(begin: 0.2, end: 0).shimmer(duration: 2.seconds, delay: 1.seconds),

        const SizedBox(height: 8),
        Text("ADVANCED STUDENT PORTAL", style: GoogleFonts.orbitron(color: s.primary, letterSpacing: 4, fontSize: 12, fontWeight: FontWeight.bold))
            .animate().fadeIn(delay: 500.ms),
      ],
    );
  }

  Widget _buildNavTabs(AppState s) {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 600),
        child: Container(
          margin: const EdgeInsets.symmetric(horizontal: 4),
          decoration: BoxDecoration(
            color: s.isDarkMode ? AppTheme.cardDark : Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Colors.grey.withOpacity(0.15)),
            boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 15)],
          ),
          padding: const EdgeInsets.all(4),
          child: TabBar(
            controller: _tabCtrl,
            indicator: BoxDecoration(
              color: s.primary,
              borderRadius: BorderRadius.circular(12),
              boxShadow: [BoxShadow(color: s.primary.withOpacity(0.4), blurRadius: 10)],
            ),
            labelColor: Colors.white,
            unselectedLabelColor: Colors.grey,
            labelStyle: GoogleFonts.orbitron(fontWeight: FontWeight.bold, fontSize: 12, letterSpacing: 1),
            dividerColor: Colors.transparent,
            tabs: const [
              Tab(child: FittedBox(child: Row(children: [Icon(Icons.dashboard_outlined, size: 16), SizedBox(width: 6), Text("DASHBOARD")]))),
              Tab(child: FittedBox(child: Row(children: [Icon(Icons.qr_code_scanner_rounded, size: 16), SizedBox(width: 6), Text("FINANCE")]))),
              Tab(child: FittedBox(child: Row(children: [Icon(Icons.link_rounded, size: 16), SizedBox(width: 6), Text("PORTAL")]))),
            ],
          ),
        ),
      ),
    ).animate().scale(duration: 400.ms, curve: Curves.easeOutBack);
  }

  Widget _buildFooter(AppState s) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 20),
      decoration: BoxDecoration(border: Border(top: BorderSide(color: Colors.grey.withOpacity(0.1)))),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text("DEVELOPED BY", style: GoogleFonts.orbitron(color: s.primary, letterSpacing: 2, fontSize: 10, fontWeight: FontWeight.bold)),
            const SizedBox(height: 2),
            const Text("S.M. Tahmid Hasan Shahria", style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold)),
          ]),
          _ScaleButton(
            onTap: () => launchUrl(Uri.parse("https://www.facebook.com/tahmid3000")),
            child: Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(color: Colors.blue.withOpacity(0.1), shape: BoxShape.circle),
              child: const Icon(Icons.facebook, color: Colors.blue, size: 20),
            ),
          )
        ],
      ),
    );
  }
}

// --- TABS ---

class DashboardTab extends StatelessWidget {
  final bool isDesktop;
  const DashboardTab({super.key, required this.isDesktop});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();

    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.only(bottom: 20),
      child: Flex(
        direction: isDesktop ? Axis.horizontal : Axis.vertical,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Left Column
          Expanded(
            flex: isDesktop ? 8 : 0,
            child: Column(children: [
              _CyberCard(
                borderLeftColor: s.primary,
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text("ACADEMIC INPUT", style: GoogleFonts.orbitron(fontSize: 20, fontWeight: FontWeight.bold)),
                  const Text("Enter your current status", style: TextStyle(fontSize: 12, color: Colors.grey, fontFamily: 'Rajdhani')),
                  const SizedBox(height: 16),
                  Row(children: [
                    Expanded(child: _NeonInput("COMPLETED CREDITS", "Ex: 50", (v) => s.updateInput(v, s.currentCGPA.toString()))),
                    const SizedBox(width: 16),
                    Expanded(child: _NeonInput("CURRENT CGPA", "Ex: 3.20", (v) => s.updateInput(s.completedCredits.toString(), v), isBold: true, color: s.primary)),
                  ])
                ]),
              ).animate().fadeIn().slideX(begin: -0.1, end: 0),

              const SizedBox(height: 16),

              _CyberCard(
                child: Column(children: [
                  Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                    Text("ACTIVE TRIMESTER", style: GoogleFonts.orbitron(fontSize: 18, fontWeight: FontWeight.bold)),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(color: s.primary.withOpacity(0.1), borderRadius: BorderRadius.circular(6), border: Border.all(color: s.primary.withOpacity(0.3))),
                      child: Text("${s.courses.fold(0.0, (sum, c) => sum + c.credit)} Cr", style: TextStyle(color: s.primary, fontWeight: FontWeight.bold)),
                    )
                  ]),
                  Divider(color: Colors.grey.withOpacity(0.1), height: 24),
                  ...s.courses.asMap().entries.map((e) => _CourseRow(e.key, e.value)),
                  const SizedBox(height: 16),
                  Row(children: [
                    Expanded(child: _CyberBtn("ADD COURSE", Icons.add, () => s.addCourse())),
                    const SizedBox(width: 12),
                    Expanded(child: _CyberBtn("ADD RETAKE", Icons.refresh, () => s.addCourse(isRetake: true), isRetake: true)),
                  ])
                ]),
              ).animate().fadeIn(delay: 100.ms).slideX(begin: -0.1, end: 0)
            ]),
          ),

          if(isDesktop) const SizedBox(width: 24),
          if(!isDesktop) const SizedBox(height: 16),

          // Right Column
          Expanded(
            flex: isDesktop ? 4 : 0,
            child: Column(children: [
              _CyberCard(
                padding: 24,
                child: Column(children: [
                  Text("PROJECTED CGPA", style: GoogleFonts.orbitron(fontSize: 10, letterSpacing: 4, color: Colors.grey)),
                  const SizedBox(height: 8),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(s.projectedCGPA.toStringAsFixed(2), style: GoogleFonts.orbitron(fontSize: 60, fontWeight: FontWeight.w900, shadows: [Shadow(color: s.primary, blurRadius: 20)])),
                  ),
                  Divider(color: Colors.grey.withOpacity(0.2), height: 24),
                  Row(mainAxisAlignment: MainAxisAlignment.spaceAround, children: [
                    _StatItem("THIS SEM", s.semesterGPA.toStringAsFixed(2)),
                    _StatItem("TOTAL CR", s.totalCredits.toStringAsFixed(0)),
                  ]),
                  const SizedBox(height: 16),
                  _CyberBtn("CALCULATE", null, () => s.calcCGPA(), filled: true)
                ]),
              ).animate().fadeIn().slideX(begin: 0.1, end: 0),

              const SizedBox(height: 16),

              _CyberCard(
                borderColor: AppTheme.green.withOpacity(0.3),
                bgColor: AppTheme.green.withOpacity(0.05),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    const Icon(Icons.track_changes, color: AppTheme.green, size: 16),
                    const SizedBox(width: 8),
                    Text("FUTURE TARGET", style: GoogleFonts.orbitron(color: AppTheme.green, fontWeight: FontWeight.bold, fontSize: 12, letterSpacing: 2)),
                  ]),
                  const SizedBox(height: 12),
                  _NeonInput("SELECT DEPT", "Choose...", (v) => s.targetDegreeCr = double.tryParse(v)??0, isDropdown: true, items: {"138":"CSE (138)","140":"EEE (140)","125":"BBA"}, color: AppTheme.green),
                  const SizedBox(height: 8),
                  Row(children: [
                    Expanded(child: _NeonInput("TOTAL CR", "138", (v) => s.targetDegreeCr = double.tryParse(v)??0, color: AppTheme.green)),
                    const SizedBox(width: 12),
                    Expanded(child: _NeonInput("GOAL CGPA", "4.00", (v) => s.targetCGPA = double.tryParse(v)??0, color: AppTheme.green)),
                  ]),
                  const SizedBox(height: 12),
                  _CyberBtn("CALCULATE", null, () => s.calcTarget(), color: AppTheme.green),
                  if(s.targetMessage.isNotEmpty)
                    Container(
                      margin: const EdgeInsets.only(top: 12),
                      padding: const EdgeInsets.all(10),
                      width: double.infinity,
                      decoration: BoxDecoration(color: Colors.black26, borderRadius: BorderRadius.circular(8)),
                      child: Text(s.targetMessage, textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                    ).animate().fade()
                ]),
              ).animate().fadeIn(delay: 100.ms).slideX(begin: 0.1, end: 0),

              const SizedBox(height: 16),

              _CyberCard(
                borderColor: s.primary.withOpacity(0.5),
                child: Column(children: [
                  Text("UIU GRADING MATRIX", style: GoogleFonts.orbitron(fontSize: 12, fontWeight: FontWeight.bold, color: s.primary, letterSpacing: 1)),
                  const SizedBox(height: 4),
                  Text("Updated Policy", style: GoogleFonts.rajdhani(fontSize: 10, color: Colors.grey)),
                  Divider(color: Colors.grey.withOpacity(0.1)),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    physics: const BouncingScrollPhysics(),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(minWidth: 250),
                      child: Table(
                        defaultVerticalAlignment: TableCellVerticalAlignment.middle,
                        columnWidths: const {0: FlexColumnWidth(2), 1: FlexColumnWidth(1), 2: FlexColumnWidth(1)},
                        children: [
                          _row("90 - 100", "A", "4.00", s.primary, true),
                          _row("86 - 89", "A-", "3.67", AppTheme.cyan),
                          _row("82 - 85", "B+", "3.33", null),
                          _row("78 - 81", "B", "3.00", AppTheme.cyan),
                          _row("74 - 77", "B-", "2.67", null),
                          _row("70 - 73", "C+", "2.33", null),
                          _row("66 - 69", "C", "2.00", null),
                          _row("62 - 65", "D+", "1.67", Colors.orange),
                          _row("58 - 61", "D", "1.33", Colors.orange),
                          _row("55 - 57", "D-", "1.00", Colors.orange),
                          _row("00 - 54", "F", "0.00", AppTheme.red, true),
                        ],
                      ),
                    ),
                  )
                ]),
              ).animate().fadeIn(delay: 200.ms).slideX(begin: 0.1, end: 0)
            ]),
          )
        ],
      ),
    );
  }

  TableRow _row(String m, String g, String p, Color? c, [bool bold=false]) {
    return TableRow(children: [
      Padding(padding: const EdgeInsets.symmetric(vertical: 4), child: Text(m, style: const TextStyle(fontSize: 11))),
      Text(g, style: TextStyle(color: c, fontWeight: bold ? FontWeight.w900 : FontWeight.bold, fontSize: 11)),
      Text(p, textAlign: TextAlign.right, style: TextStyle(color: c, fontWeight: bold ? FontWeight.w900 : FontWeight.bold, fontSize: 11)),
    ]);
  }
}

class FinanceTab extends StatelessWidget {
  final bool isDesktop;
  const FinanceTab({super.key, required this.isDesktop});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();

    // FIX: Using SingleChildScrollView as the top wrapper to allow infinite vertical space
    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.only(bottom: 20),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 900),
          child: _CyberCard(
            padding: 24,
            child: Column(children: [
              Row(children: [
                Icon(Icons.qr_code_scanner_rounded, color: s.primary, size: 32),
                const SizedBox(width: 16),
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text("FINANCE", style: GoogleFonts.orbitron(fontSize: 24, fontWeight: FontWeight.bold)),
                  const Text("FEE ESTIMATOR", style: TextStyle(fontSize: 10, letterSpacing: 2, color: Colors.grey, fontFamily: 'Rajdhani')),
                ])
              ]),
              Divider(color: Colors.grey.withOpacity(0.2), height: 32),

              // Inputs
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _NeonInput("DEPARTMENT", "CSE (6500)", (v) => s.feeRate = double.tryParse(v)??6500, isDropdown: true, items: {"6500":"CSE","6000":"EEE","5500":"BBA"}),
                  const SizedBox(height: 16),
                  Row(children: [
                    Expanded(child: _NeonInput("NEW CR", "0", (v) => s.feeNewCr = double.tryParse(v)??0)),
                    const SizedBox(width: 12),
                    Expanded(child: _NeonInput("RATE", "6500", (v) => s.feeRate = double.tryParse(v)??6500)),
                  ]),
                  const SizedBox(height: 16),
                  _NeonInput("RETAKE CR", "0", (v) => s.feeRetakeCr = double.tryParse(v)??0, color: Colors.orange),
                  const SizedBox(height: 16),

                  // --- NEW WAIVER / SCHOLARSHIP POPUP SELECTOR ---
                  Text("WAIVER / SCHOLARSHIP", style: GoogleFonts.orbitron(fontSize: 10, fontWeight: FontWeight.bold, color: Colors.grey, letterSpacing: 1)),
                  const SizedBox(height: 6),
                  _WaiverSelector(s: s),

                  const SizedBox(height: 32),

                  // Receipt Section
                  Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(color: s.isDarkMode ? Colors.black26 : Colors.grey[100], borderRadius: BorderRadius.circular(16), border: Border.all(color: Colors.grey.withOpacity(0.2))),
                    child: Column(children: [
                      _ReceiptRow("Tuition", s.feeTuition),
                      _ReceiptRow("Waiver (${s.applicableWaiverPct.toInt()}%)", s.feeWaiver, AppTheme.green, true),
                      _ReceiptRow("Retake", s.feeRetake, Colors.orange),
                      _ReceiptRow("Registration", 5000),
                      const Divider(height: 24),
                      Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                        Text("TOTAL", style: GoogleFonts.orbitron(fontSize: 24, fontWeight: FontWeight.bold)),
                        Text("${s.feeTotal.toInt()} Tk", style: GoogleFonts.orbitron(fontSize: 24, fontWeight: FontWeight.bold, color: s.primary)),
                      ]),
                      const SizedBox(height: 16),
                      _ReceiptRow("Inst 1 (40%)", s.inst1, null, false, true),
                      _ReceiptRow("Inst 2 (30%)", s.inst2, null, false, true),
                      _ReceiptRow("Inst 3 (30%)", s.inst3, null, false, true),
                      const SizedBox(height: 20),
                      _CyberBtn("UPDATE TOTAL", null, () => s.calcFees(), filled: true)
                    ]),
                  ),
                ],
              )
            ]),
          ).animate().fadeIn().slideY(begin: 0.1, end: 0),
        ),
      ),
    );
  }
}

// --- NEW WIDGET: Waiver Selector Popup ---
class _WaiverSelector extends StatelessWidget {
  final AppState s;
  const _WaiverSelector({required this.s});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () {
        showModalBottomSheet(
          context: context,
          backgroundColor: Colors.transparent,
          isScrollControlled: true,
          builder: (context) => Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: s.isDarkMode ? AppTheme.bgDark : Colors.white,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
              border: Border(top: BorderSide(color: s.primary.withOpacity(0.5))),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(child: Container(width: 40, height: 4, decoration: BoxDecoration(color: Colors.grey.withOpacity(0.3), borderRadius: BorderRadius.circular(2)))),
                const SizedBox(height: 20),
                Text("SELECT WAIVER / SCHOLARSHIP", style: GoogleFonts.orbitron(fontSize: 14, fontWeight: FontWeight.bold, color: s.primary)),
                const SizedBox(height: 20),
                Wrap(
                  spacing: 12, runSpacing: 12,
                  children: [
                    _optionBtn(context, "0%", 0),
                    _optionBtn(context, "20% (Sibling/Spouse)", 20),
                    _optionBtn(context, "25% (Merit)", 25),
                    _optionBtn(context, "50% (Merit/Retake)", 50),
                    _optionBtn(context, "100% (Freedom Fighter)", 100),
                  ],
                ),
                const SizedBox(height: 20),
                _NeonInput("CUSTOM PERCENTAGE", "Enter % (e.g. 15)", (v) {
                  s.applicableWaiverPct = double.tryParse(v) ?? 0;
                  s.calcFees();
                }),
                const SizedBox(height: 20),
                _CyberBtn("DONE", Icons.check, () => Navigator.pop(context), filled: true, color: AppTheme.green),
                SizedBox(height: MediaQuery.of(context).viewInsets.bottom), // Keyboard padding
              ],
            ),
          ),
        );
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        decoration: BoxDecoration(
          color: s.isDarkMode ? Colors.black.withOpacity(0.3) : Colors.grey[50],
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: Colors.grey.withOpacity(0.2)),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
                "${s.applicableWaiverPct.toInt()}% APPLIED",
                style: TextStyle(color: s.isDarkMode ? Colors.white : Colors.black, fontWeight: FontWeight.bold, fontFamily: 'Rajdhani')
            ),
            Icon(Icons.arrow_drop_down, color: s.primary),
          ],
        ),
      ),
    );
  }

  Widget _optionBtn(BuildContext ctx, String label, double val) {
    bool isSelected = s.applicableWaiverPct == val;
    return InkWell(
      onTap: () {
        s.applicableWaiverPct = val;
        s.calcFees();
        Navigator.pop(ctx);
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        decoration: BoxDecoration(
          color: isSelected ? s.primary : s.primary.withOpacity(0.1),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: s.primary.withOpacity(isSelected ? 1 : 0.3)),
        ),
        child: Text(label, style: TextStyle(color: isSelected ? Colors.white : s.primary, fontWeight: FontWeight.bold, fontSize: 12)),
      ),
    );
  }
}

class PortalTab extends StatelessWidget {
  const PortalTab({super.key});
  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      child: Center(
        child: Padding(
          padding: const EdgeInsets.only(top: 20, bottom: 40),
          child: Wrap(
            spacing: 24, runSpacing: 24,
            alignment: WrapAlignment.center,
            children: [
              _LinkCard("UCAM", Icons.person_outline, AppTheme.orange, "https://ucam.uiu.ac.bd/"),
              _LinkCard("CLOUD", Icons.cloud_outlined, AppTheme.cyan, "https://ucamcloud.uiu.ac.bd/"),
              _LinkCard("eLMS", Icons.menu_book_rounded, Colors.blue, "https://elms.uiu.ac.bd/"),
              _LinkCard("WEBSITE", Icons.public, AppTheme.green, "https://www.uiu.ac.bd/"),
            ],
          ).animate().fadeIn().scale(),
        ),
      ),
    );
  }
}

// --- 4. REUSABLE WIDGETS ---

class AnimatedBackground extends StatelessWidget {
  const AnimatedBackground({super.key});
  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    return Stack(
      children: [
        Positioned(
          top: -100, left: -100,
          child: Container(
            width: 500, height: 500,
            decoration: BoxDecoration(shape: BoxShape.circle, color: s.primary.withOpacity(0.15), boxShadow: [BoxShadow(color: s.primary.withOpacity(0.2), blurRadius: 100)]),
          ).animate(onPlay: (c)=>c.repeat(reverse:true)).scale(duration: 4.seconds, begin: const Offset(1,1), end: const Offset(1.2,1.2)),
        ),
        Positioned(
          bottom: -100, right: -100,
          child: Container(
            width: 500, height: 500,
            decoration: BoxDecoration(shape: BoxShape.circle, color: AppTheme.purple.withOpacity(0.15), boxShadow: [BoxShadow(color: AppTheme.purple.withOpacity(0.2), blurRadius: 100)]),
          ).animate(onPlay: (c)=>c.repeat(reverse:true)).scale(duration: 5.seconds, begin: const Offset(1,1), end: const Offset(1.3,1.3)),
        ),
      ],
    );
  }
}

class _CyberCard extends StatelessWidget {
  final Widget child;
  final double padding;
  final Color? borderColor, borderLeftColor, bgColor;
  const _CyberCard({required this.child, this.padding=24, this.borderColor, this.borderLeftColor, this.bgColor});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    return _ScaleButton(
      scaleAmount: 1.0,
      onTap: (){},
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
          child: Container(
            padding: EdgeInsets.all(padding),
            decoration: BoxDecoration(
              color: bgColor ?? (s.isDarkMode ? AppTheme.cardDark : AppTheme.cardLight.withOpacity(0.8)),
              borderRadius: BorderRadius.circular(16),
              border: Border(
                top: BorderSide(color: borderColor ?? Colors.grey.withOpacity(0.1)),
                bottom: BorderSide(color: borderColor ?? Colors.grey.withOpacity(0.1)),
                right: BorderSide(color: borderColor ?? Colors.grey.withOpacity(0.1)),
                left: BorderSide(color: borderLeftColor ?? (borderColor ?? Colors.grey.withOpacity(0.1)), width: borderLeftColor!=null?4:1),
              ),
              boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 15)],
            ),
            child: child,
          ),
        ),
      ),
    );
  }
}

class _CyberBtn extends StatelessWidget {
  final String label; final IconData? icon; final VoidCallback onTap; final bool filled, isRetake; final Color? color;
  const _CyberBtn(this.label, this.icon, this.onTap, {this.filled=false, this.isRetake=false, this.color});
  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final c = color ?? (isRetake ? Colors.yellow[700]! : s.primary);
    return _ScaleButton(
      onTap: onTap,
      child: Container(
        height: 48,
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(horizontal: 8),
        decoration: BoxDecoration(
          color: filled ? c : c.withOpacity(0.1),
          border: Border.all(color: c.withOpacity(filled?0:0.5)),
          borderRadius: BorderRadius.circular(12),
          boxShadow: filled ? [BoxShadow(color: c.withOpacity(0.4), blurRadius: 12)] : [],
        ),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            if(icon!=null) Icon(icon, size: 16, color: filled?Colors.white:c),
            if(icon!=null) const SizedBox(width: 8),
            Text(label, style: GoogleFonts.orbitron(fontWeight: FontWeight.bold, fontSize: 12, color: filled?Colors.white:c, letterSpacing: 1)),
          ]),
        ),
      ),
    );
  }
}

class _ScaleButton extends StatefulWidget {
  final Widget child; final VoidCallback onTap; final double scaleAmount;
  const _ScaleButton({required this.child, required this.onTap, this.scaleAmount=0.96});
  @override
  State<_ScaleButton> createState() => _ScaleButtonState();
}
class _ScaleButtonState extends State<_ScaleButton> {
  bool _isPressed = false;
  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTapDown: (_) => setState(() => _isPressed = true),
      onTapUp: (_) { setState(() => _isPressed = false); widget.onTap(); },
      onTapCancel: () => setState(() => _isPressed = false),
      child: AnimatedScale(
        scale: _isPressed ? widget.scaleAmount : 1.0,
        duration: const Duration(milliseconds: 100),
        child: widget.child,
      ),
    );
  }
}

class _NeonInput extends StatelessWidget {
  final String label, hint; final Function(String) onChange; final bool isBold, isDropdown; final Color? color; final Map<String,String>? items;
  const _NeonInput(this.label, this.hint, this.onChange, {this.isBold=false, this.color, this.isDropdown=false, this.items});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final c = color ?? s.primary;
    final deco = InputDecoration(
        filled: true,
        fillColor: s.isDarkMode ? Colors.black.withOpacity(0.3) : Colors.grey[50],
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide(color: Colors.grey.withOpacity(0.2))),
        focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide(color: c, width: 1)),
        hintText: hint, hintStyle: TextStyle(color: Colors.grey.withOpacity(0.5), fontSize: 12)
    );

    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      if(label.isNotEmpty) Text(label, style: GoogleFonts.orbitron(fontSize: 10, fontWeight: FontWeight.bold, color: Colors.grey, letterSpacing: 1)),
      const SizedBox(height: 6),
      isDropdown
          ? DropdownButtonFormField<String>(
        dropdownColor: s.isDarkMode ? AppTheme.bgDark : Colors.white,
        decoration: deco,
        style: TextStyle(color: s.isDarkMode?Colors.white:Colors.black, fontFamily: 'Rajdhani', fontWeight: FontWeight.bold),
        items: items!.entries.map((e) => DropdownMenuItem(value: e.key, child: Text(e.value))).toList(),
        onChanged: (v) => onChange(v!),
      )
          : TextFormField(
        style: TextStyle(fontWeight: isBold?FontWeight.bold:FontWeight.normal, color: isBold?c:null, fontFamily: 'Rajdhani'),
        decoration: deco,
        onChanged: onChange,
        keyboardType: TextInputType.number,
      )
    ]);
  }
}

class _CourseRow extends StatelessWidget {
  final int idx; final Course c;
  const _CourseRow(this.idx, this.c);
  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final isRetake = c.isRetake;
    final col = isRetake ? Colors.orange : s.primary;

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
          color: isRetake ? Colors.orange.withOpacity(0.05) : (s.isDarkMode ? Colors.black.withOpacity(0.3) : Colors.grey[100]),
          border: Border.all(color: isRetake ? Colors.orange.withOpacity(0.3) : Colors.grey.withOpacity(0.2)),
          borderRadius: BorderRadius.circular(10)
      ),
      child: Column(
        children: [
          Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            Text(isRetake ? "RETAKE" : "COURSE ${idx+1}", style: GoogleFonts.orbitron(fontSize: 10, fontWeight: FontWeight.bold, color: col, letterSpacing: 1)),
            GestureDetector(onTap: () => s.removeCourse(c.id), child: const Icon(Icons.close, size: 16, color: Colors.red))
          ]),
          const SizedBox(height: 8),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Row(children: [
              SizedBox(width: 80, child: _miniDrop(c.credit, [1.0, 1.5, 2.0, 3.0, 4.0, 4.5], (v) => s.updateCourse(c.id, cr: v), s)),
              if(isRetake) ...[
                const SizedBox(width: 8),
                SizedBox(width: 80, child: _miniDrop(c.oldGrade==0?null:c.oldGrade, [0.0, 1.0, 1.33, 1.67, 2.0, 2.33], (v) => s.updateCourse(c.id, oldGr: v), s, "OLD")),
              ],
              const SizedBox(width: 8),
              SizedBox(width: 100, child: _miniDrop(c.grade, [4.0, 3.67, 3.33, 3.0, 2.67, 2.33, 2.0, 1.67, 1.33, 1.00, 0.0], (v) => s.updateCourse(c.id, gr: v), s, "GRADE")),
            ]),
          )
        ],
      ),
    ).animate().fadeIn().slideX(begin: -0.1, end: 0);
  }

  Widget _miniDrop(double? val, List<double> items, Function(double) change, AppState s, [String? hint]) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      decoration: BoxDecoration(color: s.isDarkMode ? Colors.black26 : Colors.white, borderRadius: BorderRadius.circular(6)),
      child: DropdownButton<double>(
        value: val, isExpanded: true, underline: Container(),
        hint: hint!=null?Text(hint, style: const TextStyle(fontSize: 10)):null,
        icon: const Icon(Icons.arrow_drop_down, size: 16),
        items: items.map((e) => DropdownMenuItem(value: e, child: Text(e.toString(), style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold)))).toList(),
        onChanged: (v) => change(v!),
      ),
    );
  }
}

class _LinkCard extends StatelessWidget {
  final String t, u; final IconData i; final Color c;
  const _LinkCard(this.t, this.i, this.c, this.u);
  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    return _ScaleButton(
      onTap: () => launchUrl(Uri.parse(u)),
      child: Container(
        width: 140, height: 140,
        decoration: BoxDecoration(
            color: s.isDarkMode ? AppTheme.cardDark : Colors.white,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: c.withOpacity(0.2)),
            gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Colors.transparent, c.withOpacity(0.05)])
        ),
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          Container(padding: const EdgeInsets.all(16), decoration: BoxDecoration(color: c.withOpacity(0.1), shape: BoxShape.circle), child: Icon(i, color: c, size: 32)),
          const SizedBox(height: 12),
          Text(t, style: GoogleFonts.orbitron(fontWeight: FontWeight.bold, fontSize: 14))
        ]),
      ),
    );
  }
}

class _ReceiptRow extends StatelessWidget {
  final String l; final double v; final Color? c; final bool isMinus, isSmall;
  const _ReceiptRow(this.l, this.v, [this.c, this.isMinus=false, this.isSmall=false]);
  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    return Padding(padding: const EdgeInsets.symmetric(vertical: 3), child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
      Text(l, style: TextStyle(color: Colors.grey, fontSize: isSmall?12:14, fontFamily: 'Rajdhani')),
      Text("${isMinus?'-':''}${v.toInt()} Tk", style: GoogleFonts.rajdhani(color: c??(s.isDarkMode?Colors.white:Colors.black), fontWeight: FontWeight.bold, fontSize: isSmall?12:16))
    ]));
  }
}

class _StatItem extends StatelessWidget {
  final String label, value;
  const _StatItem(this.label, this.value);
  @override
  Widget build(BuildContext context) {
    return Column(children: [
      Text(label, style: GoogleFonts.orbitron(fontSize: 10, letterSpacing: 2, color: Colors.grey)),
      Text(value, style: GoogleFonts.rajdhani(fontSize: 24, fontWeight: FontWeight.bold))
    ]);
  }
}

class _ColorDot extends StatelessWidget {
  final Color c;
  const _ColorDot(this.c);
  @override
  Widget build(BuildContext context) {
    return GestureDetector(onTap: () => context.read<AppState>().setPrimary(c), child: Container(margin: const EdgeInsets.symmetric(horizontal: 4), width: 12, height: 12, decoration: BoxDecoration(color: c, shape: BoxShape.circle, boxShadow: [BoxShadow(color: c, blurRadius: 6)])));
  }
}