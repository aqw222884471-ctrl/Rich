import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:test_app/models.dart';
import 'package:test_app/account_dialog.dart';
import 'package:test_app/components.dart'; 

class AccountsPage extends StatefulWidget {
  const AccountsPage({super.key});
  @override
  State<AccountsPage> createState() => _AccountsPageState();
}

class _AccountsPageState extends State<AccountsPage> {
  List<Account> myAccounts = [];
  bool isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadAccounts();
  }

  Future<void> _loadAccounts() async {
    final supabase = Supabase.instance.client;
    try {
      final data = await supabase.from('accounts').select().order('created_at');
      if (mounted) setState(() { myAccounts = (data as List).map((e) => Account.fromMap(e)).toList(); isLoading = false; });
    } catch (e) { if (mounted) setState(() => isLoading = false); }
  }

  void _showAccountDialog({Account? account}) {
    showDialog(context: context, builder: (context) => AccountDialog(account: account, onSaved: () { _loadAccounts(); }));
  }

  Widget _getAccountIcon(String name, String type) {
    IconData icon;
    if (name.contains("房貸") || type == 'loan') icon = Icons.credit_card;
    else if (name.contains("外幣") || name.contains("USD")) icon = Icons.public;
    else icon = Icons.account_balance_wallet_rounded;
    return Icon(icon, size: 28, color: AppColors.textBlack);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bgCream,
      appBar: AppBar(title: Text('Manage Accounts', style: AppStyles.header.copyWith(fontSize: 22)), centerTitle: true, backgroundColor: Colors.transparent, elevation: 0, leading: const SizedBox(), automaticallyImplyLeading: false),
      body: isLoading ? const Center(child: CircularProgressIndicator(color: AppColors.textBlack)) : ListView.builder(
        // ✨ 修改：Padding 設為標準 20，靠 item 來撐開
        padding: const EdgeInsets.all(20), 
        itemCount: myAccounts.length + 2, // 增加一個作為墊片
        itemBuilder: (context, index) {
          // 1. 最後一個：隱形墊片 (SizedBox)
          if (index == myAccounts.length + 1) {
            return const SizedBox(height: 120);
          }
          // 2. 倒數第二個：新增按鈕
          if (index == myAccounts.length) {
            return Padding(padding: const EdgeInsets.symmetric(vertical: 20), child: NeoCard(color: AppColors.yellow, onTap: () => _showAccountDialog(), child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [const Icon(Icons.add, color: AppColors.textBlack), const SizedBox(width: 8), Text('Add New Account', style: AppStyles.label.copyWith(fontSize: 16))])));
          }
          // 3. 正常帳戶卡片
          final account = myAccounts[index];
          Color cardColor = account.type == 'loan' ? AppColors.coral : AppColors.white;
          if (account.currency == 'USD') cardColor = AppColors.green;
          return Padding(padding: const EdgeInsets.only(bottom: 16), child: NeoCard(color: cardColor, padding: EdgeInsets.zero, child: ListTile(contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8), leading: _getAccountIcon(account.name, account.type), title: Text(account.name, style: AppStyles.label.copyWith(fontSize: 16)), subtitle: Text(account.currency, style: AppStyles.label.copyWith(fontSize: 12, color: AppColors.textBlack.withOpacity(0.6))), trailing: const Icon(Icons.edit, size: 20, color: AppColors.textBlack), onTap: () => _showAccountDialog(account: account))));
        },
      ),
    );
  }
}