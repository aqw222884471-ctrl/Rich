import 'package:flutter/material.dart';

class AssetSummaryHeader extends StatelessWidget {
  final bool isNetWorth;
  final String amount;

  const AssetSummaryHeader({
    super.key, 
    required this.isNetWorth, 
    required this.amount
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        const SizedBox(height: 20),
        Text(
          isNetWorth ? "當前淨資產 (扣除貸款)" : "總資產概況", 
          style: const TextStyle(color: Colors.grey, fontSize: 16),
        ),
        const SizedBox(height: 8),
        Text(
          amount, 
          style: const TextStyle(fontSize: 36, fontWeight: FontWeight.w700),
        ),
      ],
    );
  }
}