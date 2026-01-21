import 'package:flutter/material.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:test_app/components.dart';
import 'package:test_app/currency_service.dart';

class PieChartPage extends StatefulWidget {
  const PieChartPage({super.key});
  @override
  State<PieChartPage> createState() => _PieChartPageState();
}

class _PieChartPageState extends State<PieChartPage> {
  bool isLoading = true;
  // ✨ 新增狀態：是否只看淨資產 (不含負債)
  bool showNetAssetsOnly = false;

  Map<String, double> typeBalances = {
    'asset': 0, 
    'stock': 0, 
    'loan': 0,  
  };

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    final supabase = Supabase.instance.client;
    try {
      final lastDateRes = await supabase.from('balances').select('record_date').order('record_date', ascending: false).limit(1);
      
      if (lastDateRes.isNotEmpty) {
        final lastDate = lastDateRes[0]['record_date'];
        
        final data = await supabase
            .from('balances')
            .select('amount_original, accounts(type, currency)')
            .eq('record_date', lastDate);

        double tempAsset = 0;
        double tempStock = 0;
        double tempLoan = 0;

        for (var item in data) {
          final amount = (item['amount_original'] as num).toDouble();
          final type = item['accounts']['type'];
          final currency = item['accounts']['currency'];
          
          double rate = CurrencyService.getRate(currency);
          double amountTwd = amount * rate;

          if (type == 'stock') {
            tempStock += amountTwd;
          } else if (type == 'loan') {
            tempLoan += amountTwd.abs(); 
          } else {
            tempAsset += amountTwd;
          }
        }

        setState(() {
          typeBalances['asset'] = tempAsset;
          typeBalances['stock'] = tempStock;
          typeBalances['loan'] = tempLoan;
          isLoading = false;
        });
      } else {
        setState(() => isLoading = false);
      }
    } catch (e) {
      setState(() => isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bgCream,
      appBar: AppBar(
        title: Text("ALLOCATION", style: AppStyles.header),
        centerTitle: true,
        backgroundColor: Colors.transparent,
        elevation: 0,
        automaticallyImplyLeading: false,
      ),
      body: isLoading 
        ? const Center(child: CircularProgressIndicator(color: AppColors.textBlack))
        : SingleChildScrollView(
            padding: const EdgeInsets.all(20.0),
            child: Column(
              children: [
                // ✨ 1. 切換開關：總分佈 vs 淨資產
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: AppColors.white,
                    borderRadius: BorderRadius.circular(50),
                    border: AppStyles.border,
                  ),
                  child: Row(
                    children: [
                      _buildToggleBtn("Overview", !showNetAssetsOnly),
                      _buildToggleBtn("Net Assets", showNetAssetsOnly),
                    ],
                  ),
                ),
                
                const SizedBox(height: 30),
                
                SizedBox(
                  height: 300,
                  child: PieChart(
                    PieChartData(
                      sectionsSpace: 4,
                      centerSpaceRadius: 60,
                      sections: _showingSections(),
                    ),
                  ),
                ),
                
                const SizedBox(height: 40),
                
                // ✨ 根據模式顯示不同的圖例
                _buildLegend('Cash / Saving', typeBalances['asset']!, AppColors.teal),
                _buildLegend('Stock / Invest', typeBalances['stock']!, AppColors.mustard),
                
                // 如果是淨資產模式，就不顯示負債
                if (!showNetAssetsOnly)
                  _buildLegend('Liabilities', typeBalances['loan']!, AppColors.coral),
              ],
            ),
          ),
    );
  }

  Widget _buildToggleBtn(String text, bool isActive) {
    return Expanded(
      child: GestureDetector(
        onTap: () => setState(() => showNetAssetsOnly = text == "Net Assets"),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: BoxDecoration(
            color: isActive ? AppColors.textBlack : Colors.transparent,
            borderRadius: BorderRadius.circular(40),
          ),
          alignment: Alignment.center,
          child: Text(
            text, 
            style: AppStyles.label.copyWith(
              color: isActive ? AppColors.white : AppColors.textBlack
            )
          ),
        ),
      ),
    );
  }

  List<PieChartSectionData> _showingSections() {
    double asset = typeBalances['asset']!;
    double stock = typeBalances['stock']!;
    double loan = typeBalances['loan']!;
    
    // ✨ 如果是淨資產模式，強制把負債視為 0 (不顯示)
    if (showNetAssetsOnly) loan = 0;

    double total = asset + stock + loan;
    if (total == 0) return [];

    return [
      if (asset > 0) _buildSection(asset, AppColors.teal, "Cash"),
      if (stock > 0) _buildSection(stock, AppColors.mustard, "Stock"),
      if (loan > 0)  _buildSection(loan, AppColors.coral, "Debt"),
    ];
  }

  PieChartSectionData _buildSection(double value, Color color, String title) {
    return PieChartSectionData(
      color: color,
      value: value,
      title: title,
      radius: 80,
      titleStyle: AppStyles.label.copyWith(fontSize: 14, color: Colors.white, fontWeight: FontWeight.bold),
      badgeWidget: _Badge(value),
      badgePositionPercentageOffset: 1.2,
      borderSide: AppStyles.borderSide,
    );
  }

  Widget _buildLegend(String title, double value, Color color) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8.0),
      child: NeoCard(
        padding: const EdgeInsets.all(16),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(children: [
              Container(width: 16, height: 16, decoration: BoxDecoration(color: color, border: AppStyles.border, shape: BoxShape.circle)),
              const SizedBox(width: 12),
              Text(title, style: AppStyles.label),
            ]),
            Text('¥ ${value.toStringAsFixed(0)}', style: AppStyles.amount),
          ],
        ),
      ),
    );
  }
}

class _Badge extends StatelessWidget {
  final double value;
  const _Badge(this.value);
  @override
  Widget build(BuildContext context) {
    if (value == 0) return const SizedBox();
    return Container(
      padding: const EdgeInsets.fromLTRB(8, 8, 8, 8),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(8),
        border: AppStyles.border,
        boxShadow: const [BoxShadow(color: AppColors.textBlack, offset: Offset(2,2))],
      ),
      child: Text(
        '${(value / 1000).toStringAsFixed(0)}k', 
        style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: AppColors.textBlack),
      ),
    );
  }
}