import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:test_app/models.dart';
import 'package:test_app/components.dart';

class AccountDialog extends StatefulWidget {
  final Account? account; 
  final Function() onSaved; 
  const AccountDialog({super.key, this.account, required this.onSaved});
  @override
  State<AccountDialog> createState() => _AccountDialogState();
}

class _AccountDialogState extends State<AccountDialog> {
  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _noteCtrl = TextEditingController(); // ✨ 備註控制器
  String _selectedType = 'asset';
  String _selectedCurrency = 'TWD';
  bool _isActive = true; 
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    if (widget.account != null) {
      _nameCtrl.text = widget.account!.name;
      _noteCtrl.text = widget.account!.note ?? ''; // ✨ 載入備註
      _selectedType = widget.account!.type;
      _selectedCurrency = widget.account!.currency;
      _isActive = true; 
    }
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _isLoading = true);
    final supabase = Supabase.instance.client;
    try {
      final data = {
        'name': _nameCtrl.text.trim(), 
        'type': _selectedType, 
        'currency': _selectedCurrency, 
        'is_active': _isActive,
        'note': _noteCtrl.text.trim(), // ✨ 儲存備註
      };
      if (widget.account == null) { await supabase.from('accounts').insert(data); } 
      else { await supabase.from('accounts').update(data).eq('id', widget.account!.id); }
      widget.onSaved();
      if (mounted) Navigator.pop(context);
    } catch (e) { debugPrint('Error: $e'); } finally { if (mounted) setState(() => _isLoading = false); }
  }

  Future<void> _deleteAccount() async {
    setState(() => _isLoading = true);
    try {
      final supabase = Supabase.instance.client;
      await supabase.from('accounts').delete().eq('id', widget.account!.id);
      widget.onSaved();
      if (mounted) Navigator.pop(context);
    } catch (e) { setState(() => _isLoading = false); }
  }

  @override
  Widget build(BuildContext context) {
    final isEditing = widget.account != null;
    return Dialog(
      backgroundColor: Colors.transparent, insetPadding: const EdgeInsets.all(20),
      child: NeoCard(color: AppColors.bgCream, child: SingleChildScrollView(child: Form(key: _formKey, child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [Text(isEditing ? 'Edit Account' : 'New Account', style: AppStyles.header.copyWith(fontSize: 20)), IconButton(icon: const Icon(Icons.close, color: AppColors.textBlack), onPressed: () => Navigator.pop(context))]),
        const SizedBox(height: 24),
        
        // 名稱
        TextFormField(controller: _nameCtrl, style: AppStyles.label, decoration: _neoDecoration('Name', 'e.g. 台積電'), validator: (v) => v!.isEmpty ? 'Required' : null),
        const SizedBox(height: 16),
        
        // ✨ 類型 (新增 Stock)
        DropdownButtonFormField<String>(
          value: _selectedType, 
          decoration: _neoDecoration('Type', ''), 
          dropdownColor: AppColors.white, 
          items: const [
            DropdownMenuItem(value: 'asset', child: Text('💰 Asset (現金/存款)')), 
            DropdownMenuItem(value: 'stock', child: Text('📈 Stock (股票/投資)')), // ✨ 新增選項
            DropdownMenuItem(value: 'loan', child: Text('💸 Liability (負債/貸款)')),
          ], 
          onChanged: (val) => setState(() => _selectedType = val!)
        ),
        const SizedBox(height: 16),
        
        // 幣別 (功能 4 & 5: 股票可選幣別)
        DropdownButtonFormField<String>(
          value: _selectedCurrency, 
          decoration: _neoDecoration('Currency', ''), 
          dropdownColor: AppColors.white, 
          items: const [
            DropdownMenuItem(value: 'TWD', child: Text('🇹🇼 TWD')), 
            DropdownMenuItem(value: 'USD', child: Text('🇺🇸 USD')), 
            DropdownMenuItem(value: 'JPY', child: Text('🇯🇵 JPY')),
            DropdownMenuItem(value: 'CNY', child: Text('🇨🇳 CNY')),
          ], 
          onChanged: (val) => setState(() => _selectedCurrency = val!)
        ),
        const SizedBox(height: 16),

        // ✨ 備註 (功能 4)
        TextFormField(controller: _noteCtrl, style: AppStyles.label, decoration: _neoDecoration('Note (Optional)', 'e.g. 存股用')),

        if (isEditing) ...[const SizedBox(height: 24), GestureDetector(onTap: _isLoading ? null : _deleteAccount, child: Container(width: double.infinity, padding: const EdgeInsets.all(12), decoration: BoxDecoration(border: AppStyles.border, borderRadius: BorderRadius.circular(16), color: AppColors.coral), child: const Center(child: Icon(Icons.delete_outline, color: AppColors.textBlack))))],
        const SizedBox(height: 20),
        NeoCard(color: AppColors.textBlack, borderRadius: 50, padding: const EdgeInsets.symmetric(vertical: 16), onTap: _isLoading ? null : _submit, child: Center(child: _isLoading ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2)) : Text('SAVE', style: AppStyles.header.copyWith(color: AppColors.white, fontSize: 18)))),
      ])))),
    );
  }

  InputDecoration _neoDecoration(String label, String hint) {
    return InputDecoration(labelText: label, hintText: hint, labelStyle: AppStyles.label.copyWith(color: Colors.grey), enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: AppStyles.borderSide), focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: AppStyles.borderSide.copyWith(width: 3)), filled: true, fillColor: AppColors.white);
  }
}