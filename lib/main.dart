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
  ));
  runApp(
    MultiProvider(
      providers: [ChangeNotifierProvider(create: (_) => AppState())],
      child: const UIUNexusApp(),
    ),
  );
}

// --- 1. THEME CONFIGURATION (From style.css) ---
class AppTheme {
  // Colors
  static const orange = Color(0xFFF26522);
  static const cyan = Color(0xFF22D3EE);
  static const green = Color(0xFF10B981);
  static const purple = Color(0xFFD946EF);

  // Dark Mode Colors
  static const bgDark = Color(0xFF050505);
  static const cardDark = Color(0xB3141417); // Glassy Dark
  static const textMainDark = Color(0xFFE2E8F0);
  static const textMutedDark = Color(0xFF9CA3AF);
  static const borderDark = Color(0x1AFFFFFF); // White with 10% opacity

  // Light Mode Colors
  static const bgLight = Color(0xFFF3F4F6);
  static const cardLight = Color(0xFFFFFFFF);
  static const textMainLight = Color(0xFF111827);
  static const textMutedLight = Color(0xFF4B5563);
  static const borderLight = Color(0xFFE5E7EB);
}

// --- 2. APP LOGIC (Exact replica of script.js) ---
class AppState extends ChangeNotifier {
  bool isDarkMode = true;
  Color primary = AppTheme.orange;

  void toggleTheme() { isDarkMode = !isDarkMode; notifyListeners(); }
  void setPrimary(Color c) { primary = c; notifyListeners(); }

  // Dashboard Data
  double completedCredits = 0;
  double currentCGPA = 0;
  List<Course> courses = [Course(id: 1)]; // Initial course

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
  double feeWaiverPct = 0;
  double feeScholarshipPct = 0;

  // Fee Results
  double feeTotal = 0;
  double feeTuition = 0, feeWaiver = 0, feeSch = 0, feeRetake = 0;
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
    double disWaiver = tuition * (feeWaiverPct / 100);
    double disSch = tuition * (feeScholarshipPct / 100);
    double payable = tuition - (disWaiver + disSch);
    double retakeCost = feeRetakeCr * feeRate * 0.5;

    feeTotal = payable + retakeCost + 5000;
    feeTuition = tuition; feeWaiver = disWaiver; feeSch = disSch; feeRetake = retakeCost;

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

// --- 3. UI COMPONENTS (Designing exact matches) ---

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
    final textColor = s.isDarkMode ? AppTheme.textMainDark : AppTheme.textMainLight;

    return Scaffold(
      body: Stack(
        children: [
          // 1. ANIMATED BACKGROUND BLOBS (CSS .animate-pulse-slow)
          const AnimatedBackground(),

          // 2. GLASS CONTENT
          SafeArea(
            child: Column(
              children: [
                // HEADER (Sticky Top)
                _buildHeader(s, isDesktop),

                // SCROLLABLE BODY
                Expanded(
                  child: SingleChildScrollView(
                    physics: const BouncingScrollPhysics(),
                    child: Padding(
                      padding: EdgeInsets.symmetric(horizontal: isDesktop ? 40 : 16, vertical: 20),
                      child: Column(
                        children: [
                          // HERO TITLE
                          const SizedBox(height: 20),
                          _buildHeroTitle(s, isDesktop),
                          const SizedBox(height: 40),

                          // NAV TABS (Floating Glass)
                          _buildNavTabs(s),
                          const SizedBox(height: 40),

                          // TAB CONTENT
                          AnimatedBuilder(
                            animation: _tabCtrl,
                            builder: (ctx, _) {
                              // Fade Animation on Tab Change
                              return _getTabContent(_tabCtrl.index, isDesktop)
                                  .animate(key: ValueKey(_tabCtrl.index))
                                  .fade(duration: 300.ms)
                                  .slideY(begin: 0.1, end: 0, curve: Curves.easeOut);
                            },
                          ),

                          // FOOTER
                          const SizedBox(height: 80),
                          _buildFooter(s),
                        ],
                      ),
                    ),
                  ),
                )
              ],
            ),
          )
        ],
      ),
    );
  }

  Widget _getTabContent(int index, bool isDesktop) {
    if(index == 0) return DashboardTab(isDesktop: isDesktop);
    if(index == 1) return FinanceTab(isDesktop: isDesktop);
    return const PortalTab();
  }

  Widget _buildHeader(AppState s, bool isDesktop) {
    return ClipRect(
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20), // backdrop-blur-xl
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
        // Using RichText to mimic the "bg-clip-text" gradient effect
        ShaderMask(
          shaderCallback: (bounds) => LinearGradient(colors: [s.isDarkMode ? Colors.white : Colors.black87, Colors.grey]).createShader(bounds),
          child: Text("UIU", style: GoogleFonts.orbitron(fontSize: isDesktop ? 72 : 48, fontWeight: FontWeight.w900, height: 1, color: Colors.white)),
        ),
        ShaderMask(
          shaderCallback: (bounds) => LinearGradient(colors: [s.primary, AppTheme.purple]).createShader(bounds),
          child: Text("NEXUS", style: GoogleFonts.orbitron(
              fontSize: isDesktop ? 72 : 48, fontWeight: FontWeight.w900, height: 1, color: Colors.white,
              shadows: [Shadow(color: s.primary.withOpacity(0.6), blurRadius: 20)] // Neon Glow
          )),
        ),
        const SizedBox(height: 8),
        Text("ADVANCED STUDENT PORTAL", style: GoogleFonts.orbitron(color: s.primary, letterSpacing: 4, fontSize: 12, fontWeight: FontWeight.bold)),
      ],
    );
  }

  Widget _buildNavTabs(AppState s) {
    return Container(
      width: 600,
      decoration: BoxDecoration(
        color: s.isDarkMode ? AppTheme.cardDark : Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey.withOpacity(0.15)),
        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 15)],
      ),
      padding: const EdgeInsets.all(6),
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
          Tab(child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [Icon(Icons.dashboard_outlined, size: 18), SizedBox(width: 8), Text("DASHBOARD")])),
          Tab(child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [Icon(Icons.qr_code_scanner_rounded, size: 18), SizedBox(width: 8), Text("FINANCE")])),
          Tab(child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [Icon(Icons.link_rounded, size: 18), SizedBox(width: 8), Text("PORTAL")])),
        ],
      ),
    );
  }

  Widget _buildFooter(AppState s) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 30),
      decoration: BoxDecoration(border: Border(top: BorderSide(color: Colors.grey.withOpacity(0.1)))),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        runAlignment: WrapAlignment.center,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 50, runSpacing: 20,
        children: [
          Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text("DEVELOPED BY", style: GoogleFonts.orbitron(color: s.primary, letterSpacing: 2, fontSize: 10, fontWeight: FontWeight.bold)),
            const SizedBox(height: 5),
            const Text("S.M. Tahmid Hasan Shahria", style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            const Text("CSE Dept | Batch 251 | United International University", style: TextStyle(fontSize: 12, color: Colors.grey)),
          ]),
          _ScaleButton(
            onTap: () => launchUrl(Uri.parse("https://www.facebook.com/tahmid3000")),
            child: Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: Colors.blue.withOpacity(0.1), shape: BoxShape.circle),
              child: const Icon(Icons.facebook, color: Colors.blue, size: 24),
            ),
          )
        ],
      ),
    );
  }
}

// --- TABS (Replicated with precision) ---

class DashboardTab extends StatelessWidget {
  final bool isDesktop;
  const DashboardTab({super.key, required this.isDesktop});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();

    // Layout Logic (Responsive)
    return Flex(
      direction: isDesktop ? Axis.horizontal : Axis.vertical,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // LEFT COLUMN
        Expanded(
          flex: isDesktop ? 8 : 0,
          child: Column(children: [
            _CyberCard(
              borderLeftColor: s.primary, // The left accent border
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text("ACADEMIC INPUT", style: GoogleFonts.orbitron(fontSize: 20, fontWeight: FontWeight.bold)),
                const Text("Enter your current status", style: TextStyle(fontSize: 12, color: Colors.grey, fontFamily: 'Rajdhani')),
                const SizedBox(height: 20),
                Row(children: [
                  Expanded(child: _NeonInput("COMPLETED CREDITS", "Ex: 50", (v) => s.updateInput(v, s.currentCGPA.toString()))),
                  const SizedBox(width: 20),
                  Expanded(child: _NeonInput("CURRENT CGPA", "Ex: 3.20", (v) => s.updateInput(s.completedCredits.toString(), v), isBold: true, color: s.primary)),
                ])
              ]),
            ),
            const SizedBox(height: 24),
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
                Divider(color: Colors.grey.withOpacity(0.1), height: 30),

                // Course List with Remove Button
                ...s.courses.asMap().entries.map((e) => _CourseRow(e.key, e.value)),

                const SizedBox(height: 20),
                Row(children: [
                  Expanded(child: _CyberBtn("ADD COURSE", Icons.add, () => s.addCourse())),
                  const SizedBox(width: 12),
                  Expanded(child: _CyberBtn("ADD RETAKE", Icons.refresh, () => s.addCourse(isRetake: true), isRetake: true)),
                ])
              ]),
            )
          ]),
        ),
        if(isDesktop) const SizedBox(width: 24),
        if(!isDesktop) const SizedBox(height: 24),

        // RIGHT COLUMN
        Expanded(
          flex: isDesktop ? 4 : 0,
          child: Column(children: [
            _CyberCard(
              padding: 30,
              child: Column(children: [
                Text("PROJECTED CGPA", style: GoogleFonts.orbitron(fontSize: 10, letterSpacing: 4, color: Colors.grey)),
                const SizedBox(height: 10),
                Text(s.projectedCGPA.toStringAsFixed(2), style: GoogleFonts.orbitron(fontSize: 60, fontWeight: FontWeight.w900, shadows: [Shadow(color: s.primary, blurRadius: 20)])),
                Divider(color: Colors.grey.withOpacity(0.2), height: 30),
                Row(mainAxisAlignment: MainAxisAlignment.spaceAround, children: [
                  _StatItem("THIS SEM", s.semesterGPA.toStringAsFixed(2)),
                  _StatItem("TOTAL CR", s.totalCredits.toStringAsFixed(0)),
                ]),
                const SizedBox(height: 24),
                _CyberBtn("CALCULATE", null, () => s.calcCGPA(), filled: true)
              ]),
            ),
            const SizedBox(height: 24),
            _CyberCard(
              borderColor: AppTheme.green.withOpacity(0.3),
              bgColor: AppTheme.green.withOpacity(0.05),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  const Icon(Icons.track_changes, color: AppTheme.green, size: 16),
                  const SizedBox(width: 8),
                  Text("FUTURE TARGET", style: GoogleFonts.orbitron(color: AppTheme.green, fontWeight: FontWeight.bold, fontSize: 12, letterSpacing: 2)),
                ]),
                const SizedBox(height: 16),
                _NeonInput("SELECT DEPT", "Choose...", (v) => s.targetDegreeCr = double.tryParse(v)??0, isDropdown: true, items: {"138":"CSE (138)","140":"EEE (140)","125":"BBA"}, color: AppTheme.green),
                const SizedBox(height: 10),
                _NeonInput("DEGREE CREDITS", "138", (v) => s.targetDegreeCr = double.tryParse(v)??0, color: AppTheme.green),
                const SizedBox(height: 10),
                _NeonInput("TARGET CGPA", "4.00", (v) => s.targetCGPA = double.tryParse(v)??0, color: AppTheme.green),
                const SizedBox(height: 16),
                _CyberBtn("CALCULATE", null, () => s.calcTarget(), color: AppTheme.green),
                if(s.targetMessage.isNotEmpty)
                  Container(
                    margin: const EdgeInsets.only(top: 12),
                    padding: const EdgeInsets.all(10),
                    width: double.infinity,
                    color: Colors.black12,
                    child: Text(s.targetMessage, textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.bold)),
                  ).animate().fade()
              ]),
            ),
            const SizedBox(height: 24),
            _CyberCard(
              borderColor: s.primary.withOpacity(0.5),
              child: Column(children: [
                Text("GRADING MATRIX", style: GoogleFonts.orbitron(fontSize: 10, fontWeight: FontWeight.bold, color: s.primary, letterSpacing: 1)),
                Divider(color: Colors.grey.withOpacity(0.1)),
                Table(
                  defaultVerticalAlignment: TableCellVerticalAlignment.middle,
                  children: [
                    const TableRow(children: [Text("MARKS", style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold)), Text("GRD", style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold)), Text("GP", textAlign: TextAlign.right, style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold))]),
                    _tableRow("90-100", "A", "4.00", s.primary),
                    _tableRow("86-89", "A-", "3.67", AppTheme.cyan),
                    _tableRow("82-85", "B+", "3.33", null),
                    _tableRow("78-81", "B", "3.00", AppTheme.cyan),
                    _tableRow("74-77", "B-", "2.67", null),
                    _tableRow("70-73", "C+", "2.33", Colors.grey),
                    _tableRow("0-54", "F", "0.00", Colors.red, true),
                  ],
                )
              ]),
            )
          ]),
        )
      ],
    );
  }

  TableRow _tableRow(String m, String g, String gp, Color? c, [bool bold = false]) {
    return TableRow(
        decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: Colors.white10))),
        children: [
          Padding(padding: const EdgeInsets.symmetric(vertical: 4), child: Text(m, style: const TextStyle(fontSize: 10))),
          Text(g, style: TextStyle(color: c, fontWeight: bold?FontWeight.bold:FontWeight.normal, fontSize: 10)),
          Text(gp, textAlign: TextAlign.right, style: const TextStyle(fontSize: 10)),
        ]
    );
  }
}

class FinanceTab extends StatelessWidget {
  final bool isDesktop;
  const FinanceTab({super.key, required this.isDesktop});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 900),
        child: _CyberCard(
          padding: 32,
          child: Column(children: [
            Row(children: [
              Icon(Icons.qr_code_scanner_rounded, color: s.primary, size: 32),
              const SizedBox(width: 16),
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text("FINANCE", style: GoogleFonts.orbitron(fontSize: 24, fontWeight: FontWeight.bold)),
                const Text("FEE ESTIMATOR", style: TextStyle(fontSize: 10, letterSpacing: 2, color: Colors.grey, fontFamily: 'Rajdhani')),
              ])
            ]),
            Divider(color: Colors.grey.withOpacity(0.2), height: 40),
            Flex(
              direction: isDesktop ? Axis.horizontal : Axis.vertical,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: Column(children: [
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
                  _PresetButtons("SCHOLARSHIP", ["25","50"], (v){s.feeScholarshipPct=v;s.calcFees();}, (v)=>s.feeScholarshipPct=double.tryParse(v)??0),
                  const SizedBox(height: 12),
                  _PresetButtons("WAIVER", ["20","25","50"], (v){s.feeWaiverPct=v;s.calcFees();}, (v)=>s.feeWaiverPct=double.tryParse(v)??0),
                ])),
                if(isDesktop) const SizedBox(width: 40),
                if(!isDesktop) const SizedBox(height: 40),
                Expanded(child: Container(
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(color: s.isDarkMode ? Colors.black26 : Colors.grey[100], borderRadius: BorderRadius.circular(16), border: Border.all(color: Colors.grey.withOpacity(0.2))),
                  child: Column(children: [
                    _ReceiptRow("Tuition", s.feeTuition),
                    _ReceiptRow("Scholarship", s.feeSch, AppTheme.purple, true),
                    _ReceiptRow("Waiver", s.feeWaiver, AppTheme.green, true),
                    _ReceiptRow("Retake", s.feeRetake, Colors.orange),
                    _ReceiptRow("Registration", 5000),
                    const Divider(height: 30),
                    Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                      Text("TOTAL", style: GoogleFonts.orbitron(fontSize: 24, fontWeight: FontWeight.bold)),
                      Text("${s.feeTotal.toInt()} Tk", style: GoogleFonts.orbitron(fontSize: 24, fontWeight: FontWeight.bold, color: s.primary)),
                    ]),
                    const SizedBox(height: 20),
                    _ReceiptRow("Inst 1 (40%)", s.inst1, null, false, true),
                    _ReceiptRow("Inst 2 (30%)", s.inst2, null, false, true),
                    _ReceiptRow("Inst 3 (30%)", s.inst3, null, false, true),
                    const SizedBox(height: 24),
                    _CyberBtn("UPDATE", null, () => s.calcFees(), filled: true)
                  ]),
                ))
              ],
            )
          ]),
        ),
      ),
    );
  }
}

class PortalTab extends StatelessWidget {
  const PortalTab({super.key});
  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (ctx, constr) {
      return Center(
        child: Wrap(
          spacing: 24, runSpacing: 24,
          alignment: WrapAlignment.center,
          children: [
            _LinkCard("UCAM", Icons.person_outline, AppTheme.orange, "https://ucam.uiu.ac.bd/"),
            _LinkCard("CLOUD", Icons.cloud_outlined, AppTheme.cyan, "https://ucamcloud.uiu.ac.bd/"),
            _LinkCard("eLMS", Icons.menu_book_rounded, Colors.blue, "https://elms.uiu.ac.bd/"),
            _LinkCard("WEBSITE", Icons.public, AppTheme.green, "https://www.uiu.ac.bd/"),
          ],
        ),
      );
    });
  }
}

// --- 4. REUSABLE WIDGETS (THE CYBERPUNK KIT) ---

class AnimatedBackground extends StatelessWidget {
  const AnimatedBackground({super.key});
  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    // Blobs that animate position and color hue (using flutter_animate)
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
    // CSS: .cyber-card with hover effect
    return _ScaleButton(
      scaleAmount: 1.0, // No shrink on click, just hover effect logic if we were on web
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
        decoration: BoxDecoration(
          color: filled ? c : c.withOpacity(0.1),
          border: Border.all(color: c.withOpacity(filled?0:0.5)),
          borderRadius: BorderRadius.circular(12),
          boxShadow: filled ? [BoxShadow(color: c.withOpacity(0.4), blurRadius: 12)] : [],
        ),
        child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          if(icon!=null) Icon(icon, size: 16, color: filled?Colors.white:c),
          if(icon!=null) const SizedBox(width: 8),
          Text(label, style: GoogleFonts.orbitron(fontWeight: FontWeight.bold, fontSize: 12, color: filled?Colors.white:c, letterSpacing: 1)),
        ]),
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

    // CSS: .course-row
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
          Row(children: [
            Expanded(child: _miniDrop(c.credit, [1.0, 1.5, 2.0, 3.0, 4.0, 4.5], (v) => s.updateCourse(c.id, cr: v), s)),
            if(isRetake) ...[
              const SizedBox(width: 8),
              Expanded(child: _miniDrop(c.oldGrade==0?null:c.oldGrade, [0.0, 1.0, 1.33, 1.67, 2.0, 2.33], (v) => s.updateCourse(c.id, oldGr: v), s, "OLD")),
            ],
            const SizedBox(width: 8),
            Expanded(flex: 2, child: _miniDrop(c.grade, [4.0, 3.67, 3.33, 3.0, 2.67, 2.33, 2.0, 0.0], (v) => s.updateCourse(c.id, gr: v), s, "GRADE")),
          ])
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

class _PresetButtons extends StatelessWidget {
  final String label; final List<String> opts; final Function(double) onP; final Function(String) onC;
  const _PresetButtons(this.label, this.opts, this.onP, this.onC);
  @override
  Widget build(BuildContext context) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(label, style: GoogleFonts.orbitron(fontSize: 10, fontWeight: FontWeight.bold, color: Colors.grey)),
      const SizedBox(height: 4),
      Row(children: [
        ...opts.map((o) => Expanded(child: Padding(padding: const EdgeInsets.only(right: 6), child: OutlinedButton(
            style: OutlinedButton.styleFrom(padding: EdgeInsets.zero, side: BorderSide(color: Colors.grey.withOpacity(0.3))),
            onPressed: () => onP(double.parse(o)), child: Text("$o%", style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold))
        )))),
        Expanded(child: SizedBox(height: 36, child: _NeonInput("", "Custom", onC)))
      ])
    ]);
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