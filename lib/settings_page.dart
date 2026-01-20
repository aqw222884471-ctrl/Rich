import 'package:flutter/material.dart';
import 'package:test_app/components.dart';
import 'package:test_app/accounts_page.dart'; 

class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bgCream,
      appBar: AppBar(title: Text('SETTINGS', style: AppStyles.header.copyWith(fontSize: 24)), centerTitle: true, backgroundColor: Colors.transparent, elevation: 0, automaticallyImplyLeading: false),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Text("General", style: AppStyles.label.copyWith(fontSize: 16, color: Colors.grey)),
          const SizedBox(height: 12),
          // 這邊只是範例，實際點擊不會跳轉，因為 Accounts 已經移到底部導航了
          // 你可以改成 "About App" 之類的
          NeoCard(color: AppColors.white, child: Row(children: [Container(padding: const EdgeInsets.all(10), decoration: BoxDecoration(color: AppColors.mustard, borderRadius: BorderRadius.circular(12), border: AppStyles.border), child: const Icon(Icons.info_outline, color: AppColors.textBlack)), const SizedBox(width: 16), Expanded(child: Text("About Echo Money", style: AppStyles.label.copyWith(fontSize: 16))), const Icon(Icons.arrow_forward_ios, size: 16, color: AppColors.textBlack)])),
        ],
      ),
    );
  }
}