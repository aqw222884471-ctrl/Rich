import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:intl/intl.dart';
import 'package:test_app/models.dart';
import 'package:test_app/components.dart';
import 'package:test_app/currency_service.dart';

// ---------------------------------------------------------------------------
// 頁面 1: 記帳輸入頁面 (SettlementEntryPage)
// ---------------------------------------------------------------------------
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
  Map<String, String> previousValues = {}; // 儲存上一筆資料作為提示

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
      await CurrencyService.fetchRates(); // 確保匯率是最新的
      final accData = await supabase.from('accounts').select().order('name');
      final accList = (accData as List).map((json) => Account.fromMap(json)).toList();

      for (var acc in accList) {
        controllers[acc.id] = TextEditingController();
      }

      // 1. 抓取當日記錄 (如果有的話，要填入編輯)
      final dateStr = DateFormat('yyyy-MM-dd').format(currentDate);
      final recordData = await supabase.from('balances').select().eq('record_date', dateStr);

      // 2. 抓取近期記錄 (用來當作預設值 Hint)
      final lastDataQuery = await supabase
          .from('balances')
          .select('account_id, amount_original')
          .order('record_date', ascending: false)
          .limit(50);

      Map<String, double> lastValuesMap = {};
      for (var item in lastDataQuery) {
        final accId = item['account_id'] as String;
        if (!lastValuesMap.containsKey(accId)) {
          lastValuesMap[accId] = (item['amount_original'] as num).toDouble();
        }
      }

      // 3. 填入數據
      for (var acc in accList) {
        final record = recordData.firstWhere(
          (r) => r['account_id'] == acc.id,
          orElse: () => <String, dynamic>{},
        );

        if (record.isNotEmpty) {
          // 當天有資料 -> 直接填入
          final amount = (record['amount_original'] as num).toDouble();
          controllers[acc.id]!.text = amount.toStringAsFixed(0);
          previousValues[acc.id] = amount.toStringAsFixed(0);
        } else {
          // 當天沒資料 -> 設定 Hint (預設值)
          if (lastValuesMap.containsKey(acc.id)) {
            previousValues[acc.id] = lastValuesMap[acc.id]!.toStringAsFixed(0);
          } else {
            previousValues[acc.id] = "0";
          }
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
      String text = controllers[acc.id]!.text;

      // 如果輸入框為空，但有預設值 (Hint)，則使用預設值
      if (text.isEmpty && previousValues.containsKey(acc.id) && previousValues[acc.id] != "0") {
        text = previousValues[acc.id]!;
      }

      if (text.isEmpty) continue;

      final val = double.tryParse(text) ?? 0;
      double rate = CurrencyService.getRate(acc.currency);
      double amountTwd = val * rate;

      upsertData.add({
        'account_id': acc.id,
        'amount_original': val,
        'amount_twd': amountTwd,
        'record_date': dateStr
      });
    }

    if (upsertData.isNotEmpty) {
      try {
        // 先刪除舊的 (避免重複)，再插入新的
        await supabase.from('balances').delete().eq('record_date', dateStr);
        await supabase.from('balances').insert(upsertData);
        if (mounted) Navigator.pop(context);
      } catch (e) {
        debugPrint('Save Error: $e');
      }
    } else {
      if (mounted) Navigator.pop(context);
    }
  }

  void _onKeyTap(String value) {
    if (activeAccountId == null) return;
    final controller = controllers[activeAccountId!];
    if (controller == null) return;
    setState(() {
      final text = controller.text;
      if (value == 'DONE') {
        activeAccountId = null;
      } else if (value == '⌫') {
        if (text.isNotEmpty) controller.text = text.substring(0, text.length - 1);
      } else if (value == '.') {
        if (!text.contains('.')) controller.text = text + value;
      } else {
        if (text == '0') controller.text = value; else controller.text = text + value;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final dateStr = DateFormat('yyyy-MM-dd').format(currentDate);
    final isKeyboardOpen = activeAccountId != null;

    return Scaffold(
      backgroundColor: AppColors.bgCream,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: AppColors.textBlack),
          onPressed: () => Navigator.pop(context)
        ),
        title: Text(dateStr, style: AppStyles.header.copyWith(fontSize: 24)),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: GestureDetector(
              onTap: () => Navigator.pushReplacement(
                context, 
                MaterialPageRoute(builder: (context) => const HistoryCalendarPage())
              ),
              child: const NeoCard(
                width: 44, 
                height: 44, 
                borderRadius: 12, 
                padding: EdgeInsets.zero, 
                color: AppColors.yellow, 
                child: Icon(Icons.calendar_month, color: AppColors.textBlack, size: 24)
              ),
            ),
          )
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: isLoading
                ? const Center(child: CircularProgressIndicator(color: AppColors.textBlack))
                : ListView.builder(
                    padding: const EdgeInsets.all(20),
                    itemCount: accounts.length,
                    itemBuilder: (context, index) {
                      final acc = accounts[index];
                      final isActive = activeAccountId == acc.id;
                      
                      Color cardColor = AppColors.white;
                      if (acc.type == 'loan') cardColor = AppColors.coral;
                      else if (acc.type == 'stock') cardColor = AppColors.teal.withOpacity(0.3);
                      else if (acc.currency == 'USD') cardColor = AppColors.green;

                      if (isActive) cardColor = AppColors.yellow;

                      String hintText = previousValues[acc.id] ?? "0";
                      double rate = 1.0;
                      if (acc.currency != 'TWD') rate = CurrencyService.getRate(acc.currency);

                      return Padding(
                        padding: const EdgeInsets.only(bottom: 16),
                        child: NeoCard(
                          color: cardColor,
                          onTap: () => setState(() => activeAccountId = acc.id),
                          child: Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.all(8),
                                decoration: BoxDecoration(
                                  color: Colors.white.withOpacity(0.5),
                                  shape: BoxShape.circle,
                                  border: AppStyles.border
                                ),
                                child: Text(acc.currency, style: AppStyles.label.copyWith(fontSize: 10))
                              ),
                              const SizedBox(width: 16),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(acc.name, style: AppStyles.label.copyWith(fontSize: 16)),
                                    if (acc.note != null && acc.note!.isNotEmpty)
                                      Text(acc.note!, style: AppStyles.label.copyWith(fontSize: 12, color: Colors.grey[700])),
                                    
                                    // 顯示參考匯率
                                    if (acc.currency != 'TWD')
                                      Padding(
                                        padding: const EdgeInsets.only(top: 4),
                                        child: Text(
                                          "Ex: 1 ${acc.currency} ≈ ${rate.toStringAsFixed(1)} TWD",
                                          style: AppStyles.label.copyWith(
                                            fontSize: 10, 
                                            color: AppColors.textBlack.withOpacity(0.6)
                                          ),
                                        ),
                                      ),
                                  ],
                                )
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                                decoration: BoxDecoration(
                                  color: AppColors.white,
                                  border: AppStyles.border,
                                  borderRadius: BorderRadius.circular(10)
                                ),
                                child: Text(
                                  controllers[acc.id]!.text.isEmpty ? hintText : controllers[acc.id]!.text,
                                  style: AppStyles.amount.copyWith(
                                    fontSize: 18,
                                    color: controllers[acc.id]!.text.isEmpty ? Colors.grey[400] : AppColors.textBlack
                                  )
                                )
                              )
                            ]
                          )
                        )
                      );
                    },
                  ),
          ),
          Padding(
            padding: const EdgeInsets.all(20),
            child: NeoCard(
              color: AppColors.textBlack,
              borderRadius: 50,
              onTap: _saveSettlement,
              padding: const EdgeInsets.symmetric(vertical: 16),
              child: Center(
                child: Text("SAVE RECORD", style: AppStyles.header.copyWith(color: AppColors.white, fontSize: 20))
              )
            )
          ),
          AnimatedContainer(
            duration: const Duration(milliseconds: 300),
            height: isKeyboardOpen ? 280 : 0,
            decoration: BoxDecoration(
              color: AppColors.white,
              border: Border(top: BorderSide(color: AppColors.textBlack, width: 2))
            ),
            child: isKeyboardOpen ? _buildNeoKeypad() : null
          ),
        ],
      ),
    );
  }

  Widget _buildNeoKeypad() {
    return Column(
      children: [
        Expanded(child: Row(children: [_key('1'), _key('2'), _key('3')])),
        Expanded(child: Row(children: [_key('4'), _key('5'), _key('6')])),
        Expanded(child: Row(children: [_key('7'), _key('8'), _key('9')])),
        Expanded(child: Row(children: [_key('.'), _key('0'), _key('⌫')]))
      ]
    );
  }

  Widget _key(String value) {
    return Expanded(
      child: GestureDetector(
        onTap: () => _onKeyTap(value),
        child: Container(
          margin: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            color: AppColors.bgCream,
            borderRadius: BorderRadius.circular(12),
            border: AppStyles.border,
            boxShadow: [const BoxShadow(color: AppColors.textBlack, offset: Offset(2, 2))]
          ),
          alignment: Alignment.center,
          child: Text(value, style: AppStyles.header.copyWith(fontSize: 24))
        )
      )
    );
  }
}

// ---------------------------------------------------------------------------
// 頁面 2: 歷史日曆頁面 (HistoryCalendarPage)
// ---------------------------------------------------------------------------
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
      for (var item in data) {
        dates.add(item['record_date'] as String);
      }
      setState(() {
        recordedDates = dates.toList();
        isLoading = false;
      });
    } catch (e) {
      setState(() => isLoading = false);
    }
  }

  void _changeMonth(int offset) {
    setState(() {
      focusedMonth = DateTime(focusedMonth.year, focusedMonth.month + offset);
    });
  }

  @override
  Widget build(BuildContext context) {
    final monthStr = DateFormat('MMMM yyyy').format(focusedMonth);
    final daysInMonth = DateUtils.getDaysInMonth(focusedMonth.year, focusedMonth.month);
    final firstDayOfMonth = DateTime(focusedMonth.year, focusedMonth.month, 1);
    final offset = firstDayOfMonth.weekday % 7;

    return Scaffold(
      backgroundColor: AppColors.bgCream,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        leading: IconButton(
          icon: const Icon(Icons.close, color: AppColors.textBlack),
          onPressed: () => Navigator.pop(context)
        ),
        title: Text("HISTORY", style: AppStyles.header)
      ),
      body: Column(
        children: [
          // 1. 月份切換列
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                IconButton(
                  icon: const Icon(Icons.arrow_back_ios, color: AppColors.textBlack),
                  onPressed: () => _changeMonth(-1),
                ),
                Text(monthStr, style: AppStyles.label.copyWith(fontSize: 20)),
                IconButton(
                  icon: const Icon(Icons.arrow_forward_ios, color: AppColors.textBlack),
                  onPressed: () => _changeMonth(1),
                ),
              ],
            ),
          ),

          // 2. 星期標題
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: ["S", "M", "T", "W", "T", "F", "S"]
                .map((d) => Text(d, style: AppStyles.header.copyWith(fontSize: 16, color: Colors.grey)))
                .toList(),
          ),
          
          const SizedBox(height: 10),

          // 3. 日曆網格 (排版與功能優化)
          Expanded(
            child: isLoading
                ? const Center(child: CircularProgressIndicator(color: AppColors.textBlack))
                : GridView.builder(
                    padding: const EdgeInsets.all(16),
                    gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 7,
                      crossAxisSpacing: 8,
                      mainAxisSpacing: 8,
                    ),
                    itemCount: daysInMonth + offset,
                    itemBuilder: (context, index) {
                      // 處理空白日期 (補齊第一天之前的空格)
                      if (index < offset) return const SizedBox();

                      final day = index - offset + 1;
                      final date = DateTime(focusedMonth.year, focusedMonth.month, day);
                      final dateStr = DateFormat('yyyy-MM-dd').format(date);
                      final hasData = recordedDates.contains(dateStr);
                      final isToday = DateUtils.isSameDay(date, DateTime.now());

                      return GestureDetector(
                        onTap: () => Navigator.pushReplacement(
                          context,
                          MaterialPageRoute(builder: (context) => SettlementEntryPage(targetDate: date))
                        ),
                        child: Container(
                          decoration: BoxDecoration(
                            // 今天顯示黃色背景，其他白色
                            color: isToday ? AppColors.yellow : AppColors.white,
                            border: AppStyles.border,
                            borderRadius: BorderRadius.circular(8),
                            // 沒選中的日子才顯示陰影，避免畫面太雜
                            boxShadow: (!hasData && !isToday) 
                              ? [const BoxShadow(color: AppColors.textBlack, offset: Offset(2, 2))] 
                              : [],
                          ),
                          alignment: Alignment.center,
                          child: hasData 
                            ? Container(
                                // ✨ 用圓形色塊標示有資料的日子
                                width: 38,
                                height: 38,
                                decoration: const BoxDecoration(
                                  color: AppColors.teal,
                                  shape: BoxShape.circle,
                                ),
                                alignment: Alignment.center,
                                child: Text(
                                  "$day",
                                  style: AppStyles.label.copyWith(
                                    color: Colors.white,
                                    fontSize: 14,
                                    fontWeight: FontWeight.bold
                                  ),
                                ),
                              )
                            : Text(
                                "$day",
                                style: AppStyles.label.copyWith(
                                  color: isToday ? AppColors.textBlack : Colors.grey[700]
                                ),
                              ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}