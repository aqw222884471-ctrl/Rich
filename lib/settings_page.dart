import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:test_app/components.dart';

class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key});
  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  final _nameCtrl = TextEditingController();
  
  // ✨ 新增：目標設定控制器
  final _goalNameCtrl = TextEditingController(); 
  final _goalAmountCtrl = TextEditingController(); 
  
  bool _isEditingName = false;
  bool _isEditingGoal = false; 

  @override
  void initState() {
    super.initState();
    _loadSettings();
  }

  Future<void> _loadSettings() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      _nameCtrl.text = prefs.getString('owner_name') ?? 'Echo';
      // ✨ 讀取目標設定
      _goalNameCtrl.text = prefs.getString('target_name') ?? 'Savings Goal';
      double goal = prefs.getDouble('target_amount') ?? 1000000;
      _goalAmountCtrl.text = goal.toStringAsFixed(0);
    });
  }

  Future<void> _saveName() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('owner_name', _nameCtrl.text);
    setState(() => _isEditingName = false);
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Name Saved!")));
  }

  Future<void> _saveGoal() async {
    final prefs = await SharedPreferences.getInstance();
    double goal = double.tryParse(_goalAmountCtrl.text) ?? 0;
    
    // ✨ 儲存目標名稱與金額
    String goalName = _goalNameCtrl.text.isEmpty ? "My Goal" : _goalNameCtrl.text;
    await prefs.setString('target_name', goalName);
    await prefs.setDouble('target_amount', goal);
    
    setState(() {
      _goalNameCtrl.text = goalName; // 確保顯示正確
      _isEditingGoal = false;
    });
    
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Goal Saved!")));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bgCream,
      appBar: AppBar(
        title: Text('SETTINGS', style: AppStyles.header.copyWith(fontSize: 24)), 
        centerTitle: true, 
        backgroundColor: Colors.transparent, 
        elevation: 0, 
        automaticallyImplyLeading: false
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          // --- 1. 個人資料 ---
          Text("Profile", style: AppStyles.label.copyWith(fontSize: 16, color: Colors.grey)),
          const SizedBox(height: 12),
          NeoCard(
            color: AppColors.white, 
            child: Row(
              children: [
                Container(padding: const EdgeInsets.all(10), decoration: BoxDecoration(color: AppColors.teal, borderRadius: BorderRadius.circular(12), border: AppStyles.border), child: const Icon(Icons.person, color: Colors.white)),
                const SizedBox(width: 16),
                Expanded(
                  child: _isEditingName 
                  ? TextField(controller: _nameCtrl, decoration: const InputDecoration(hintText: "Enter Name"), autofocus: true)
                  : Text(_nameCtrl.text, style: AppStyles.header.copyWith(fontSize: 20))
                ),
                IconButton(
                  icon: Icon(_isEditingName ? Icons.check : Icons.edit, color: AppColors.textBlack),
                  onPressed: () {
                    if (_isEditingName) _saveName();
                    else setState(() => _isEditingName = true);
                  },
                )
              ],
            )
          ),

          const SizedBox(height: 30),

          // --- 2. 存錢目標 (新增功能) ---
          Text("Financial Goal", style: AppStyles.label.copyWith(fontSize: 16, color: Colors.grey)),
          const SizedBox(height: 12),
          NeoCard(
            color: AppColors.white, 
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(10), 
                          decoration: BoxDecoration(color: AppColors.mustard, borderRadius: BorderRadius.circular(12), border: AppStyles.border), 
                          child: const Icon(Icons.flag, color: AppColors.textBlack)
                        ),
                        const SizedBox(width: 16),
                        Text("Target Setting", style: AppStyles.label.copyWith(fontSize: 16)),
                      ],
                    ),
                    IconButton(
                      icon: Icon(_isEditingGoal ? Icons.check : Icons.edit, color: AppColors.textBlack),
                      onPressed: () {
                        if (_isEditingGoal) _saveGoal();
                        else setState(() => _isEditingGoal = true);
                      },
                    )
                  ],
                ),
                
                if (_isEditingGoal) ...[
                  const Divider(height: 24, thickness: 2, color: AppColors.textBlack),
                  // 編輯模式
                  TextField(
                    controller: _goalNameCtrl,
                    decoration: const InputDecoration(labelText: "Project Name", hintText: "e.g. Dream House"),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _goalAmountCtrl,
                    decoration: const InputDecoration(labelText: "Target Amount", hintText: "e.g. 1000000"),
                    keyboardType: TextInputType.number,
                  ),
                ] else ...[
                  // 顯示模式
                  const SizedBox(height: 12),
                  Padding(
                    padding: const EdgeInsets.only(left: 58), 
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(_goalNameCtrl.text, style: AppStyles.label.copyWith(color: Colors.grey[600], fontSize: 14)),
                        Text("¥ ${_formatCurrency(_goalAmountCtrl.text)}", style: AppStyles.header.copyWith(fontSize: 24)),
                      ],
                    ),
                  ),
                ]
              ],
            )
          ),
          
          const SizedBox(height: 30),

          // --- 3. 系統資訊 ---
          Text("System", style: AppStyles.label.copyWith(fontSize: 16, color: Colors.grey)),
          const SizedBox(height: 12),
          NeoCard(
            color: AppColors.white, 
            child: Row(
              children: [
                Container(padding: const EdgeInsets.all(10), decoration: BoxDecoration(color: AppColors.textBlack, borderRadius: BorderRadius.circular(12), border: AppStyles.border), child: const Icon(Icons.info_outline, color: AppColors.white)), 
                const SizedBox(width: 16), 
                Expanded(child: Text("About Echo Money", style: AppStyles.label.copyWith(fontSize: 16))), 
                const Icon(Icons.arrow_forward_ios, size: 16, color: AppColors.textBlack)
              ]
            )
          ),

          // ✨ 關鍵修正：底部隱形墊片 (120px)
          // 這會確保滑到底時，最後一個卡片不會被導航列擋住
          const SizedBox(height: 120), 
        ],
      ),
    );
  }

  String _formatCurrency(String value) {
    if (value.isEmpty) return "0";
    double v = double.tryParse(value) ?? 0;
    return v.toStringAsFixed(0).replaceAllMapped(RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'), (Match m) => '${m[1]},');
  }
}