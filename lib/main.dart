import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:test_app/components.dart';       
import 'package:test_app/chart_widget.dart';     
import 'package:test_app/currency_service.dart'; 
import 'package:test_app/settlement_page.dart';  
import 'package:test_app/accounts_page.dart';    
import 'package:test_app/settings_page.dart';
import 'package:test_app/pie_chart_page.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    await Supabase.initialize(
      url: 'https://axmcploeigezmniiynen.supabase.co',
      anonKey: 'sb_publishable_WFcpOsqLig9Tm88emOoRyg_Ev0QFC3r', 
    );
  } catch (e) {
    debugPrint("⚠️ Supabase init error: $e");
  }
  runApp(const NeoExpenseApp());
}

class NeoExpenseApp extends StatelessWidget {
  const NeoExpenseApp({super.key});
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Echo Money',
      theme: ThemeData(
        scaffoldBackgroundColor: AppColors.bgCream,
        fontFamily: 'Roboto', 
        useMaterial3: true,
      ),
      home: const MainScreen(),
    );
  }
}

class MainScreen extends StatefulWidget {
  const MainScreen({super.key});
  @override
  State<MainScreen> createState() => _MainScreenState();
}

class _MainScreenState extends State<MainScreen> {
  int _currentIndex = 0;
  final List<Widget> _pages = [
    const HomePage(),
    const PieChartPage(), 
    const AccountsPage(), 
    const SettingsPage(), 
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bgCream,
      body: Stack(
        children: [
          _pages[_currentIndex],
          
          Positioned(
            left: 0,
            right: 0,
            bottom: 30, 
            child: Center(
              child: Container(
                height: 70,
                width: 320, 
                decoration: BoxDecoration(
                  color: AppColors.bgCream.withOpacity(0.95),
                  borderRadius: BorderRadius.circular(35),
                  border: AppStyles.border, 
                  boxShadow: AppStyles.shadow, 
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly, 
                  children: [
                    _buildNavItem(Icons.home_rounded, 0),
                    _buildNavItem(Icons.pie_chart_rounded, 1), 
                    _buildNavItem(Icons.account_balance_wallet_rounded, 2),
                    _buildNavItem(Icons.settings_rounded, 3),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildNavItem(IconData icon, int index) {
    final isSelected = _currentIndex == index;
    return GestureDetector(
      onTap: () => setState(() => _currentIndex = index),
      child: NeoCard(
        width: 50, height: 50, 
        borderRadius: 16,
        padding: EdgeInsets.zero,
        color: isSelected ? AppColors.yellow : Colors.transparent, 
        useShadow: isSelected, 
        child: Icon(icon, size: 24, color: AppColors.textBlack),
      ),
    );
  }
}

class HomePage extends StatefulWidget {
  const HomePage({super.key});
  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  bool isLoading = true;
  bool isNetWorthView = false; 
  double displayAmount = 0; 
  List<FlSpot> assetSpots = [];
  List<FlSpot> liabilitySpots = [];
  Map<int, String> xLabels = {};
  
  int _selectedMonthRange = 3; 
  String _ownerName = "Echo";

  String _targetName = "Savings Goal"; 
  double _targetAmount = 1000000;
  double _currentPureAssets = 0;
  double _progressPercent = 0.0;

  @override
  void initState() {
    super.initState();
    _initData();
  }

  Future<void> _initData() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      _ownerName = prefs.getString('owner_name') ?? "Echo"; 
      _targetName = prefs.getString('target_name') ?? "Savings Goal"; 
      _targetAmount = prefs.getDouble('target_amount') ?? 1000000;
    });
    
    Future.microtask(() async {
        await CurrencyService.fetchRates(context);
        await _loadDashboardData();
    });
  }

  Future<void> _loadDashboardData() async {
    final supabase = Supabase.instance.client;
    try {
      final cutoffDate = DateTime.now().subtract(Duration(days: _selectedMonthRange * 30));
      final dateStr = DateFormat('yyyy-MM-dd').format(cutoffDate);

      final data = await supabase
          .from('balances')
          .select('amount_original, record_date, accounts(name, type, currency)')
          .gte('record_date', dateStr) 
          .order('record_date', ascending: true);

      if (data.isNotEmpty) {
        _processData(data);
      } else {
        _loadDemoData();
      }
      
      if (mounted) setState(() => isLoading = false);
    } catch (e) {
      debugPrint("Data Error: $e");
      if (mounted) {
        _loadDemoData();
        setState(() => isLoading = false);
      }
    }
  }

  void _processData(List<dynamic> data) {
    Map<String, double> dailyPureAssets = {}; 
    Map<String, double> dailyLiabilities = {};
    List<String> sortedDates = [];

    for (var item in data) {
      final date = item['record_date'] as String;
      final amount = (item['amount_original'] as num).toDouble();
      final currency = item['accounts']['currency'] as String;
      final type = item['accounts']['type'] as String;
      
      double rate = CurrencyService.getRate(currency);
      double amountTwd = amount * rate;
      
      if (!sortedDates.contains(date)) sortedDates.add(date);
      dailyPureAssets.putIfAbsent(date, () => 0);
      dailyLiabilities.putIfAbsent(date, () => 0);

      if (type == 'loan') {
        dailyLiabilities[date] = dailyLiabilities[date]! + amountTwd.abs();
      } else {
        dailyPureAssets[date] = dailyPureAssets[date]! + amountTwd.abs();
      }
    }

    sortedDates.sort();
    
    assetSpots = [];
    liabilitySpots = [];
    xLabels = {};

    int interval = 1;
    if (sortedDates.length > 20) interval = (sortedDates.length / 6).ceil();

    for (int i = 0; i < sortedDates.length; i++) {
      String dateStr = sortedDates[i];
      int xIndex = i;
      double currentPureAsset = dailyPureAssets[dateStr] ?? 0;
      double currentLiability = dailyLiabilities[dateStr] ?? 0;

      assetSpots.add(FlSpot(xIndex.toDouble(), currentPureAsset));
      liabilitySpots.add(FlSpot(xIndex.toDouble(), currentLiability));

      if (i % interval == 0 || i == sortedDates.length - 1) {
        DateTime dt = DateTime.parse(dateStr);
        xLabels[xIndex] = DateFormat('MM/dd').format(dt);
      }
    }

    if (sortedDates.isNotEmpty) {
      String lastDate = sortedDates.last;
      double lastPureAssets = dailyPureAssets[lastDate] ?? 0;
      double lastLiabilities = dailyLiabilities[lastDate] ?? 0;

      _currentPureAssets = lastPureAssets;
      if (_targetAmount > 0) {
        _progressPercent = (_currentPureAssets / _targetAmount).clamp(0.0, 1.0);
      } else {
        _progressPercent = 0.0;
      }

      if (isNetWorthView) {
        displayAmount = lastPureAssets;
      } else {
        displayAmount = lastPureAssets - lastLiabilities;
      }
    }
  }

  void _loadDemoData() {
    displayAmount = 0;
    _currentPureAssets = 0;
    _progressPercent = 0;
    assetSpots = [const FlSpot(0, 0)];
    liabilitySpots = [];
    xLabels = {0: 'No Data'};
  }

  void _toggleView(bool showNetWorth) {
    setState(() {
      isNetWorthView = showNetWorth;
      _loadDashboardData(); 
    });
  }

  void _changeTimeRange(int months) {
    setState(() {
      _selectedMonthRange = months;
      isLoading = true;
    });
    _loadDashboardData();
  }

  String _formatCurrency(double amount) {
    return '¥ ${amount.toStringAsFixed(0).replaceAllMapped(
      RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'), 
      (Match m) => '${m[1]},'
    )}';
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final dayStr = DateFormat('dd').format(now);
    final monthStr = DateFormat('MM').format(now);
    final weekDayStr = DateFormat('EEEE').format(now).toUpperCase();

    return SafeArea(
      bottom: false,
      child: isLoading 
          ? const Center(child: CircularProgressIndicator(color: AppColors.textBlack))
          : SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Header
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text("HELLO, $_ownerName", style: AppStyles.label.copyWith(fontSize: 14, color: Colors.grey)),
                          const SizedBox(height: 4),
                          Text("TODAY IS", style: AppStyles.header.copyWith(fontSize: 22)), 
                          const SizedBox(height: 0),
                          Container(width: 98, height: 3, color: AppColors.textBlack),
                        ],
                      ),
                      Transform.rotate(
                        angle: 0.0, 
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(weekDayStr, style: AppStyles.label.copyWith(fontSize: 14)),
                            Text("$monthStr/$dayStr", style: AppStyles.header.copyWith(fontSize: 34, height: 1.0)),
                          ],
                        ),
                      ),
                    ],
                  ),
                  
                  const SizedBox(height: 16),

                  // Toggle
                  Center(
                    child: Container(
                      padding: const EdgeInsets.all(4),
                      decoration: BoxDecoration(color: AppColors.textBlack, borderRadius: BorderRadius.circular(30)),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          _buildTabButton("Total Assets", !isNetWorthView),
                          _buildTabButton("Net Assets", isNetWorthView),
                        ],
                      ),
                    ),
                  ),

                  const SizedBox(height: 10),

                  // Big Number
                  Center(
                    child: Column(
                      children: [
                        Text(
                          isNetWorthView ? "Pure Assets (No Debt)" : "Total Net Worth (Asset - Debt)",
                          style: AppStyles.label.copyWith(color: Colors.grey[600], fontSize: 16),
                        ),
                        const SizedBox(height: 4),
                        Text(_formatCurrency(displayAmount), style: AppStyles.header.copyWith(fontSize: 40)),
                      ],
                    ),
                  ),

                  const SizedBox(height: 8),
                  
                  // Dropdown
                  Align(
                    alignment: Alignment.centerRight,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      decoration: BoxDecoration(color: AppColors.white, borderRadius: BorderRadius.circular(30), border: AppStyles.border),
                      child: DropdownButtonHideUnderline(
                        child: DropdownButton<int>(
                          value: _selectedMonthRange,
                          icon: const Icon(Icons.keyboard_arrow_down),
                          items: const [
                            DropdownMenuItem(value: 1, child: Text("Last 30 Days")),
                            DropdownMenuItem(value: 3, child: Text("Last 3 Months")),
                            DropdownMenuItem(value: 6, child: Text("Last 6 Months")),
                            DropdownMenuItem(value: 12, child: Text("Last Year")),
                          ], 
                          onChanged: (val) {
                            if (val != null) {
                              setState(() { _selectedMonthRange = val; isLoading = true; });
                              _loadDashboardData();
                            }
                          }
                        ),
                      ),
                    ),
                  ),

                  const SizedBox(height: 8),

                  // Chart
                  SizedBox(
                    height: 180, 
                    child: CombinedTrendChart(
                      assetSpots: assetSpots,
                      liabilitySpots: liabilitySpots,
                      showTwoLines: !isNetWorthView, 
                      xLabels: xLabels,
                    ),
                  ),

                  const SizedBox(height: 24),

                  // Goal Progress Bar
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppColors.white,
                      border: AppStyles.border,
                      borderRadius: BorderRadius.circular(20),
                      boxShadow: AppStyles.shadow
                    ),
                    child: Column(
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(_targetName.toUpperCase(), style: AppStyles.label.copyWith(fontSize: 14, color: Colors.grey[600])),
                            Text("${(_progressPercent * 100).toStringAsFixed(1)}%", style: AppStyles.label.copyWith(fontSize: 16)),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Stack(
                          children: [
                            Container(
                              height: 14,
                              width: double.infinity,
                              decoration: BoxDecoration(
                                color: AppColors.bgCream,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: AppColors.textBlack, width: 2),
                              ),
                            ),
                            FractionallySizedBox(
                              widthFactor: _progressPercent,
                              child: Container(
                                height: 14,
                                decoration: BoxDecoration(
                                  color: AppColors.green,
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(color: AppColors.textBlack, width: 2),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Align(
                          alignment: Alignment.centerRight,
                          child: Text(
                            "Target: ¥ ${(_targetAmount / 10000).toStringAsFixed(0)}萬",
                            style: AppStyles.label.copyWith(fontSize: 12, color: Colors.grey[600]),
                          ),
                        )
                      ],
                    ),
                  ),

                  const SizedBox(height: 24),

                  // NEW RECORD
                  NeoCard(
                    color: AppColors.yellow,
                    borderRadius: 50,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    useShadow: true, 
                    onTap: () async {
                      await Navigator.push(
                        context, 
                        MaterialPageRoute(builder: (context) => const SettlementEntryPage())
                      );
                      _loadDashboardData(); 
                    },
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.add_circle, size: 30, color: AppColors.textBlack), 
                        const SizedBox(width: 12),
                        Text("NEW RECORD", style: AppStyles.header.copyWith(fontSize: 22)),
                      ],
                    ),
                  ),

                  // 墊片
                  const SizedBox(height: 120),
                ],
              ),
            ),
    );
  }

  Widget _buildTabButton(String text, bool isActive) {
    return GestureDetector(
      onTap: () {
        // ✨✨✨ 這裡修正了：判斷是否等於 "Net Assets" ✨✨✨
        if (!isActive) _toggleView(text == "Net Assets");
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 10),
        decoration: BoxDecoration(
          color: isActive ? AppColors.teal : Colors.transparent,
          borderRadius: BorderRadius.circular(25),
        ),
        child: Text(
          text,
          style: AppStyles.label.copyWith(
            color: isActive ? Colors.white : Colors.white70,
            fontSize: 14,
          ),
        ),
      ),
    );
  }
}