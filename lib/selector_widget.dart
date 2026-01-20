import 'package:flutter/material.dart';

class ViewTypeSelector extends StatelessWidget {
  final bool currentView;
  final Function(bool) onChanged;

  const ViewTypeSelector({
    super.key, 
    required this.currentView, 
    required this.onChanged
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 16),
      child: SegmentedButton<bool>(
        segments: const [
          ButtonSegment(
            value: false, 
            label: Text('總資產'), 
            icon: Icon(Icons.account_balance)
          ),
          ButtonSegment(
            value: true, 
            label: Text('淨資產'), 
            icon: Icon(Icons.savings)
          ),
        ],
        selected: {currentView},
        onSelectionChanged: (v) => onChanged(v.first),
      ),
    );
  }
}