import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:intl/intl.dart';

import 'package:test_app/components.dart';       
import 'package:test_app/chart_widget.dart';     
import 'package:test_app/currency_service.dart'; 
import 'package:test_app/settlement_page.dart';  
import 'package:test_app/accounts_page.dart';    
import 'package:test_app/settings_page.dart';    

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
    const AccountsPage(), 
    const SettingsPage(), 
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bgCream,
      body: _pages[_currentIndex],
      
      floatingActionButtonLocation: FloatingActionButtonLocation.centerDocked,
      floatingActionButton: Padding(
        padding: const EdgeInsets.only(bottom: 30),
        child: Container(
          height: 70,
          width: 280, 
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
              _buildNavItem(Icons.account_balance_wallet_rounded, 1),
              _buildNavItem(Icons.settings_rounded, 2),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildNavItem(IconData icon, int index) {
    final isSelected = _currentIndex == index;
    return GestureDetector(
      onTap: () => setState(() => _currentIndex = index),
      child: NeoCard(
        width: 55, height: 55, 
        borderRadius: 18,
        padding: EdgeInsets.zero,
        color: isSelected ? AppColors.yellow : Colors.transparent, 
        useShadow: isSelected, 
        child: Icon(icon, size: 28, color: AppColors.textBlack),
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
  
  // 狀態控制：是否顯示淨資產 (true=淨資產, false=總資產+負債)
  bool isNetWorthView = false; 

  // 顯示用的金額
  double displayAmount = 0; 

  // 圖表數據
  List<FlSpot> assetSpots = [];      // 資產線
  List<FlSpot> liabilitySpots = [];  // 負債線
  Map<int, String> xLabels = {};

  @override
  void initState() {
    super.initState();
    _initData();
  }

  Future<void> _initData() async {
    Future.microtask(() async {
        await CurrencyService.fetchRates(context);
        await _loadDashboardData();
    });
  }

  Future<void> _loadDashboardData() async {
    final supabase = Supabase.instance.client;
    try {
      final data = await supabase
          .from('balances')
          .select('amount_original, record_date, accounts(name, type, currency)') 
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
    // 每日資產總和 (正)
    Map<String, double> dailyAssets = {};
    // 每日負債總和 (負，但畫圖時會轉正)
    Map<String, double> dailyLiabilities = {};
    // 每日淨值 (資產+負債)
    Map<String, double> dailyNetWorth = {};

    List<String> sortedDates = [];

    for (var item in data) {
      final date = item['record_date'] as String;
      final amount = (item['amount_original'] as num).toDouble();
      final currency = item['accounts']['currency'] as String;
      final type = item['accounts']['type'] as String;
      
      double rate = CurrencyService.getRate(currency);
      double amountTwd = amount * rate;
      
      if (!sortedDates.contains(date)) sortedDates.add(date);

      // 初始化
      dailyAssets.putIfAbsent(date, () => 0);
      dailyLiabilities.putIfAbsent(date, () => 0);
      dailyNetWorth.putIfAbsent(date, () => 0);

      if (type == 'loan') {
        // 負債：邏輯上記為負數 (計算淨值用)
        dailyLiabilities[date] = dailyLiabilities[date]! - amountTwd.abs();
        dailyNetWorth[date] = dailyNetWorth[date]! - amountTwd.abs();
      } else {
        // 資產：記為正數
        dailyAssets[date] = dailyAssets[date]! + amountTwd.abs();
        dailyNetWorth[date] = dailyNetWorth[date]! + amountTwd.abs();
      }
    }

    sortedDates.sort();
    
    // 取最近 7 天
    int startIndex = (sortedDates.length > 7) ? sortedDates.length - 7 : 0;
    
    // 重置圖表數據
    assetSpots = [];
    liabilitySpots = [];
    xLabels = {};

    for (int i = startIndex; i < sortedDates.length; i++) {
      String dateStr = sortedDates[i];
      int xIndex = i - startIndex;
      
      // 根據模式決定要塞什麼數據進去
      if (isNetWorthView) {
        // 模式A: 淨值模式 -> assetSpots 顯示淨值，liabilitySpots 留空
        double net = dailyNetWorth[dateStr] ?? 0;
        assetSpots.add(FlSpot(xIndex.toDouble(), net));
      } else {
        // 模式B: 總資產模式 
        // 資產線 (綠色)：維持正數 -> 越多越高
        double asset = dailyAssets[dateStr] ?? 0;
        assetSpots.add(FlSpot(xIndex.toDouble(), asset));

        // 負債線 (紅色)：✨ 這裡取絕對值 abs() ✨
        // 這樣負債就變成正數顯示 (例如 -200萬 變成 200萬)
        // 視覺上：負債減少 (200萬 -> 100萬)，曲線就會往下走
        double liability = dailyLiabilities[dateStr] ?? 0;
        liabilitySpots.add(FlSpot(xIndex.toDouble(), liability.abs()));
      }

      DateTime dt = DateTime.parse(dateStr);
      xLabels[xIndex] = DateFormat('MM/dd').format(dt);
    }

    // 更新中間的大數字 (取最新一天的值)
    if (sortedDates.isNotEmpty) {
      String lastDate = sortedDates.last;
      if (isNetWorthView) {
        displayAmount = dailyNetWorth[lastDate] ?? 0;
      } else {
        // 總資產模式顯示總資產
        displayAmount = dailyAssets[lastDate] ?? 0;
      }
    }
  }

  void _loadDemoData() {
    displayAmount = 0;
    assetSpots = [const FlSpot(0, 0), const FlSpot(1, 0)];
    liabilitySpots = [];
    xLabels = {0: 'No', 1: 'Data'};
  }

  // 切換模式並重整圖表
  void _toggleView(bool showNetWorth) {
    setState(() {
      isNetWorthView = showNetWorth;
      _loadDashboardData(); 
    });
  }

  String _formatCurrency(double amount) {
    return '¥ ${amount.abs().toStringAsFixed(0).replaceAllMapped(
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
              padding: const EdgeInsets.fromLTRB(20, 10, 20, 120),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  
                  // 1️⃣ Header
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text("TODAYS", style: AppStyles.header.copyWith(fontSize: 42)), 
                        Transform.rotate(
                          angle: 0.0, 
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text(weekDayStr, style: AppStyles.label.copyWith(fontSize: 14)),
                              Text("$monthStr/$dayStr", style: AppStyles.header.copyWith(fontSize: 32, height: 1.0)),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  
                  const SizedBox(height: 20),

                  // 2️⃣ 切換按鈕
                  Center(
                    child: Container(
                      padding: const EdgeInsets.all(4),
                      decoration: BoxDecoration(
                        color: AppColors.textBlack,
                        borderRadius: BorderRadius.circular(30),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          _buildTabButton("Total Assets", !isNetWorthView),
                          _buildTabButton("Net Worth", isNetWorthView),
                        ],
                      ),
                    ),
                  ),

                  const SizedBox(height: 30),

                  // 3️⃣ 中央大數字
                  Center(
                    child: Column(
                      children: [
                        Text(
                          isNetWorthView ? "Total Balance" : "Total Assets",
                          style: AppStyles.label.copyWith(color: Colors.grey[600], fontSize: 16),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          _formatCurrency(displayAmount),
                          style: AppStyles.header.copyWith(fontSize: 40), 
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 20),

                  // 4️⃣ 圖表區域
                  SizedBox(
                    height: 300, 
                    child: CombinedTrendChart(
                      assetSpots: assetSpots,
                      liabilitySpots: liabilitySpots,
                      showTwoLines: !isNetWorthView, // 只有在 "Total Assets" 模式才顯示兩條線
                      xLabels: xLabels,
                    ),
                  ),

                  const SizedBox(height: 40),

                  // 5️⃣ NEW RECORD 按鈕
                  NeoCard(
                    color: AppColors.yellow,
                    borderRadius: 50,
                    padding: const EdgeInsets.symmetric(vertical: 22),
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
                ],
              ),
            ),
    );
  }

  Widget _buildTabButton(String text, bool isActive) {
    return GestureDetector(
      onTap: () {
        if (!isActive) _toggleView(text == "Net Worth");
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