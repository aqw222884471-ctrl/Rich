import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

// 1. 顏色定義 (Neo-Brutalism Palette)
class AppColors {
  static const Color bgCream = Color(0xFFF3EBD7); 
  static const Color textBlack = Color(0xFF1D1D1D); 
  
  static const Color teal = Color(0xFF2E4D61);   
  static const Color orange = Color(0xFFD3640D); 
  static const Color yellow = Color(0xFFEEDE77); 
  static const Color green = Color(0xFF856652);  
  static const Color pink = Color(0xFFF3F2D1);   
  static const Color coral = Color(0xFFE57373);  
  static const Color mustard = Color(0xFFF1C050);
  static const Color white = Colors.white;
}

// 2. 風格定義
class AppStyles {
  // 單一邊框定義 (給 InputDecoration 用)
  static const BorderSide borderSide = BorderSide(color: AppColors.textBlack, width: 2.0);

  // 完整邊框 (給 Container 用)
  static Border get border => Border.fromBorderSide(borderSide);
  
  // 硬陰影
  static List<BoxShadow> get shadow => [
    const BoxShadow(
      color: AppColors.textBlack,
      offset: Offset(3, 3), 
      blurRadius: 0, 
    ),
  ];

  // 字體
  static TextStyle get header => GoogleFonts.spaceGrotesk(
    fontSize: 28, 
    fontWeight: FontWeight.w900, 
    color: AppColors.textBlack
  );
  
  static TextStyle get label => GoogleFonts.spaceGrotesk(
    fontSize: 14, 
    fontWeight: FontWeight.w700, 
    color: AppColors.textBlack
  );
  
  static TextStyle get amount => GoogleFonts.spaceGrotesk(
    fontSize: 16, 
    fontWeight: FontWeight.bold, 
    color: AppColors.textBlack
  );
}

// 3. 通用卡片元件 (NeoCard)
class NeoCard extends StatelessWidget {
  final Widget child;
  final Color color;
  final double borderRadius;
  final EdgeInsetsGeometry? padding;
  final double? width;
  final double? height;
  final bool useShadow;
  final VoidCallback? onTap;

  const NeoCard({
    super.key,
    required this.child,
    this.color = Colors.white,
    this.borderRadius = 20,
    this.padding,
    this.width,
    this.height,
    this.useShadow = true,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: width,
        height: height,
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(borderRadius),
          border: AppStyles.border,
          boxShadow: useShadow ? AppStyles.shadow : [],
        ),
        child: Padding(
          padding: padding ?? const EdgeInsets.all(12),
          child: child,
        ),
      ),
    );
  }
}