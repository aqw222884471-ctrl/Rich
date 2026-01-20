import 'package:flutter/material.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:test_app/components.dart';

class CombinedTrendChart extends StatelessWidget {
  final List<FlSpot> assetSpots;     
  final List<FlSpot> liabilitySpots; 
  final bool showTwoLines;           
  final Map<int, String> xLabels;    

  const CombinedTrendChart({
    super.key,
    required this.assetSpots,
    required this.liabilitySpots,
    required this.showTwoLines,
    required this.xLabels,
  });

  @override
  Widget build(BuildContext context) {
    double maxY = 0;
    double minY = 0;

    // 1. 計算最大值 (包含資產和負債)
    if (assetSpots.isNotEmpty) {
      for (var spot in assetSpots) {
        if (spot.y > maxY) maxY = spot.y;
        if (spot.y < minY) minY = spot.y; // 淨值模式可能有負數
      }
    }
    if (showTwoLines && liabilitySpots.isNotEmpty) {
      for (var spot in liabilitySpots) {
        if (spot.y > maxY) maxY = spot.y; // 負債現在是正數，所以也要找最大值
      }
      // ✨ 雙線模式下，因為都是絕對值，地板永遠是 0
      minY = 0; 
    }

    // 增加緩衝空間
    double buffer = (maxY - minY).abs() * 0.2;
    if (buffer == 0) buffer = 1000;
    maxY += buffer;
    
    // 只有在淨值模式且真的有負債時，minY 才往下長
    if (!showTwoLines && minY < 0) {
      minY -= buffer;
    } else {
      // 其他情況 (包含雙線模式) 地板是 0
      minY = 0;
    }

    // 計算 Y 軸間隔
    double yInterval = ((maxY - minY) / 4).abs(); 
    if (yInterval == 0) yInterval = 100;

    return LineChart(
      LineChartData(
        minY: minY,
        maxY: maxY,
        gridData: FlGridData(
          show: true,
          drawVerticalLine: false,
          horizontalInterval: yInterval,
          getDrawingHorizontalLine: (value) {
            return FlLine(
              color: value == 0 ? Colors.black54 : Colors.grey.shade300,
              strokeWidth: value == 0 ? 2 : 1,
              dashArray: value == 0 ? null : [5, 5],
            );
          },
        ),
        borderData: FlBorderData(show: false),
        titlesData: FlTitlesData(
          show: true,
          rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          leftTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 45,
              interval: yInterval,
              getTitlesWidget: (value, meta) {
                if (value == 0) return const SizedBox(); 
                return Text(
                  _formatYValue(value),
                  style: AppStyles.label.copyWith(fontSize: 10, color: Colors.grey),
                );
              },
            ),
          ),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              interval: 1,
              getTitlesWidget: (value, meta) {
                int idx = value.toInt();
                if (xLabels.length > 7 && idx % 2 != 0) return const SizedBox();
                if (xLabels.containsKey(idx)) {
                  return Padding(
                    padding: const EdgeInsets.only(top: 8.0),
                    child: Text(
                      xLabels[idx]!,
                      style: AppStyles.label.copyWith(fontSize: 12),
                    ),
                  );
                }
                return const SizedBox.shrink();
              },
            ),
          ),
        ),
        lineTouchData: LineTouchData(
          touchTooltipData: LineTouchTooltipData(
            tooltipRoundedRadius: 8,
            getTooltipItems: (touchedSpots) {
              return touchedSpots.map((LineBarSpot touchedSpot) {
                // 區分資產和負債的 Tooltip 顏色
                bool isLiability = showTwoLines && touchedSpot.barIndex == 1;
                return LineTooltipItem(
                  '${isLiability ? "-" : ""}${touchedSpot.y.toInt()}', // 負債顯示時加個負號提示
                  TextStyle(
                    color: isLiability ? AppColors.coral : AppColors.teal, 
                    fontWeight: FontWeight.bold
                  ),
                );
              }).toList();
            },
          ),
        ),
        lineBarsData: [
          // 第一條線：資產
          LineChartBarData(
            spots: assetSpots,
            isCurved: true,
            color: AppColors.teal,
            barWidth: 4,
            isStrokeCapRound: true,
            dotData: const FlDotData(show: false),
            belowBarData: BarAreaData(
              show: !showTwoLines, // 淨值模式才填充
              color: AppColors.teal.withOpacity(0.1),
            ),
          ),
          // 第二條線：負債 (顯示為紅色曲線)
          if (showTwoLines)
            LineChartBarData(
              spots: liabilitySpots,
              isCurved: true,
              color: AppColors.coral, // 負債用紅色
              barWidth: 4,
              isStrokeCapRound: true,
              dotData: const FlDotData(show: false),
              belowBarData: BarAreaData(show: false),
            ),
        ],
      ),
    );
  }

  String _formatYValue(double value) {
    if (value.abs() >= 1000000) return '${(value / 1000000).toStringAsFixed(1)}M';
    if (value.abs() >= 1000) return '${(value / 1000).toStringAsFixed(0)}k';
    return value.toInt().toString();
  }
}