import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:intl/intl.dart';
import 'package:test_app/models.dart';
import 'package:test_app/components.dart';

// 記帳輸入頁面
class SettlementEntryPage extends StatefulWidget {
  final DateTime? targetDate; 
  const SettlementEntryPage({super.key, this.targetDate});
  @override
  State<SettlementEntryPage> createState() => _SettlementEntryPageState();
}

class _SettlementEntryPageState extends State<SettlementEntryPage> {
  final supabase = Supabase.instance.client;
  List<Account> accounts = [];
  Map<String, TextEditingController> controllers = {};
  double exchangeRate = 32.5; 
  bool isLoading = true;
  late DateTime currentDate;
  String? activeAccountId; 

  @override
  void initState() {
    super.initState();
    currentDate = widget.targetDate ?? DateTime.now();
    _fetchData();
  }

  Future<void> _fetchData() async {
    try {
      final accData = await supabase.from('accounts').select().order('name');
      final accList = (accData as List).map((json) => Account.fromMap(json)).toList();
      for (var acc in accList) { controllers[acc.id] = TextEditingController(); }

      final dateStr = DateFormat('yyyy-MM-dd').format(currentDate);
      final recordData = await supabase.from('balances').select().eq('record_date', dateStr); 
      
      for (var acc in accList) {
        final record = recordData.firstWhere((r) => r['account_id'] == acc.id, orElse: () => <String, dynamic>{});
        if (record.isNotEmpty) {
          final amount = (record['amount_original'] as num).toDouble();
          controllers[acc.id]!.text = amount.toStringAsFixed(0); 
        }
      }
      if (mounted) setState(() { accounts = accList; isLoading = false; });
    } catch (e) {
      if (mounted) setState(() => isLoading = false);
    }
  }

  Future<void> _saveSettlement() async {
    final List<Map<String, dynamic>> upsertData = [];
    final dateStr = DateFormat('yyyy-MM-dd').format(currentDate);

    for (var acc in accounts) {
      final text = controllers[acc.id]!.text;
      if (text.isEmpty) continue;
      final val = double.tryParse(text) ?? 0;
      double amountTwd = val;
      if (acc.currency == 'USD') amountTwd = val * exchangeRate; 
      upsertData.add({'account_id': acc.id, 'amount_original': val, 'amount_twd': amountTwd, 'record_date': dateStr});
    }

    if (upsertData.isNotEmpty) {
      try {
        await supabase.from('balances').delete().eq('record_date', dateStr);
        await supabase.from('balances').insert(upsertData);
        if (mounted) Navigator.pop(context); 
      } catch (e) { debugPrint('Save Error: $e'); }
    } else { if (mounted) Navigator.pop(context); }
  }

  void _onKeyTap(String value) {
    if (activeAccountId == null) return;
    final controller = controllers[activeAccountId!];
    if (controller == null) return;
    setState(() {
      final text = controller.text;
      if (value == 'DONE') activeAccountId = null; 
      else if (value == '⌫') { if (text.isNotEmpty) controller.text = text.substring(0, text.length - 1); }
      else if (value == '.') { if (!text.contains('.')) controller.text = text + value; }
      else { if (text == '0') controller.text = value; else controller.text = text + value; }
    });
  }

  @override
  Widget build(BuildContext context) {
    final dateStr = DateFormat('yyyy-MM-dd').format(currentDate);
    final isKeyboardOpen = activeAccountId != null;

    return Scaffold(
      backgroundColor: AppColors.bgCream,
      appBar: AppBar(
        backgroundColor: Colors.transparent, elevation: 0, centerTitle: true,
        leading: IconButton(icon: const Icon(Icons.arrow_back, color: AppColors.textBlack), onPressed: () => Navigator.pop(context)),
        title: Text(dateStr, style: AppStyles.header.copyWith(fontSize: 24)),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: GestureDetector(
              onTap: () => Navigator.pushReplacement(context, MaterialPageRoute(builder: (context) => const HistoryCalendarPage())),
              child: const NeoCard(width: 44, height: 44, borderRadius: 12, padding: EdgeInsets.zero, color: AppColors.yellow, child: Icon(Icons.calendar_month, color: AppColors.textBlack, size: 24)),
            ),
          )
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: isLoading ? const Center(child: CircularProgressIndicator(color: AppColors.textBlack)) : ListView.builder(
              padding: const EdgeInsets.all(20), itemCount: accounts.length,
              itemBuilder: (context, index) {
                final acc = accounts[index];
                final isActive = activeAccountId == acc.id;
                Color cardColor = AppColors.white;
                if (acc.type == 'loan') cardColor = AppColors.coral;
                else if (acc.currency == 'USD') cardColor = AppColors.green;
                else cardColor = index % 2 == 0 ? AppColors.pink : AppColors.mustard;
                if (isActive) cardColor = AppColors.yellow;

                return Padding(padding: const EdgeInsets.only(bottom: 16), child: NeoCard(color: cardColor, onTap: () => setState(() => activeAccountId = acc.id), child: Row(children: [Container(padding: const EdgeInsets.all(8), decoration: BoxDecoration(color: Colors.white.withOpacity(0.5), shape: BoxShape.circle, border: AppStyles.border), child: Text(acc.currency, style: AppStyles.label.copyWith(fontSize: 10))), const SizedBox(width: 16), Expanded(child: Text(acc.name, style: AppStyles.label.copyWith(fontSize: 16))), Container(padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6), decoration: BoxDecoration(color: AppColors.white, border: AppStyles.border, borderRadius: BorderRadius.circular(10)), child: Text(controllers[acc.id]?.text.isEmpty ?? true ? "0" : controllers[acc.id]!.text, style: AppStyles.amount.copyWith(fontSize: 18)))])));
              },
            ),
          ),
          Padding(padding: const EdgeInsets.all(20), child: NeoCard(color: AppColors.textBlack, borderRadius: 50, onTap: _saveSettlement, padding: const EdgeInsets.symmetric(vertical: 16), child: Center(child: Text("SAVE RECORD", style: AppStyles.header.copyWith(color: AppColors.white, fontSize: 20))))),
          AnimatedContainer(duration: const Duration(milliseconds: 300), height: isKeyboardOpen ? 280 : 0, decoration: BoxDecoration(color: AppColors.white, border: Border(top: BorderSide(color: AppColors.textBlack, width: 2))), child: isKeyboardOpen ? _buildNeoKeypad() : null),
        ],
      ),
    );
  }

  Widget _buildNeoKeypad() {
    return Column(children: [Expanded(child: Row(children: [_key('1'), _key('2'), _key('3')])), Expanded(child: Row(children: [_key('4'), _key('5'), _key('6')])), Expanded(child: Row(children: [_key('7'), _key('8'), _key('9')])), Expanded(child: Row(children: [_key('.'), _key('0'), _key('⌫')]))]);
  }
  Widget _key(String value) {
    return Expanded(child: GestureDetector(onTap: () => _onKeyTap(value), child: Container(margin: const EdgeInsets.all(4), decoration: BoxDecoration(color: AppColors.bgCream, borderRadius: BorderRadius.circular(12), border: AppStyles.border, boxShadow: [const BoxShadow(color: AppColors.textBlack, offset: Offset(2,2))]), alignment: Alignment.center, child: Text(value, style: AppStyles.header.copyWith(fontSize: 24)))));
  }
}

// 歷史日曆頁面
class HistoryCalendarPage extends StatefulWidget {
  const HistoryCalendarPage({super.key});
  @override
  State<HistoryCalendarPage> createState() => _HistoryCalendarPageState();
}

class _HistoryCalendarPageState extends State<HistoryCalendarPage> {
  final supabase = Supabase.instance.client;
  DateTime focusedMonth = DateTime.now();
  List<String> recordedDates = []; 
  bool isLoading = true;

  @override
  void initState() {
    super.initState();
    _fetchRecordedDates();
  }

  Future<void> _fetchRecordedDates() async {
    try {
      final data = await supabase.from('balances').select('record_date');
      final Set<String> dates = {};
      for (var item in data) { dates.add(item['record_date'] as String); }
      setState(() { recordedDates = dates.toList(); isLoading = false; });
    } catch (e) { setState(() => isLoading = false); }
  }

  void _changeMonth(int offset) {
    setState(() { focusedMonth = DateTime(focusedMonth.year, focusedMonth.month + offset); });
  }

  @override
  Widget build(BuildContext context) {
    final monthStr = DateFormat('MMMM yyyy').format(focusedMonth);
    final daysInMonth = DateUtils.getDaysInMonth(focusedMonth.year, focusedMonth.month);
    final firstDayOfMonth = DateTime(focusedMonth.year, focusedMonth.month, 1);
    final offset = firstDayOfMonth.weekday % 7; 

    return Scaffold(
      backgroundColor: AppColors.bgCream,
      appBar: AppBar(backgroundColor: Colors.transparent, elevation: 0, centerTitle: true, leading: IconButton(icon: const Icon(Icons.close, color: AppColors.textBlack), onPressed: () => Navigator.pop(context)), title: Text("HISTORY", style: AppStyles.header)),
      body: Column(children: [Padding(padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10), child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [IconButton(icon: const Icon(Icons.arrow_back_ios, color: AppColors.textBlack), onPressed: () => _changeMonth(-1)), Text(monthStr, style: AppStyles.label.copyWith(fontSize: 20)), IconButton(icon: const Icon(Icons.arrow_forward_ios, color: AppColors.textBlack), onPressed: () => _changeMonth(1))])), Row(mainAxisAlignment: MainAxisAlignment.spaceAround, children: ["S", "M", "T", "W", "T", "F", "S"].map((d) => Text(d, style: AppStyles.header.copyWith(fontSize: 16, color: Colors.grey))).toList()), const SizedBox(height: 10), Expanded(child: isLoading ? const Center(child: CircularProgressIndicator(color: AppColors.textBlack)) : GridView.builder(padding: const EdgeInsets.all(16), gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 7, crossAxisSpacing: 8, mainAxisSpacing: 8), itemCount: daysInMonth + offset, itemBuilder: (context, index) { if (index < offset) return const SizedBox(); final day = index - offset + 1; final date = DateTime(focusedMonth.year, focusedMonth.month, day); final dateStr = DateFormat('yyyy-MM-dd').format(date); final hasData = recordedDates.contains(dateStr); final isToday = DateUtils.isSameDay(date, DateTime.now()); return GestureDetector(onTap: () => Navigator.pushReplacement(context, MaterialPageRoute(builder: (context) => SettlementEntryPage(targetDate: date))), child: Container(decoration: BoxDecoration(color: isToday ? AppColors.yellow : AppColors.white, border: AppStyles.border, borderRadius: BorderRadius.circular(8), boxShadow: hasData ? [const BoxShadow(color: AppColors.textBlack, offset: Offset(2,2))] : []), alignment: Alignment.center, child: Stack(alignment: Alignment.center, children: [Text("$day", style: AppStyles.label), if (hasData) const Positioned(bottom: 2, right: 2, child: Icon(Icons.star, size: 10, color: AppColors.teal))]))); }))]),
    );
  }
}