import 'dart:math' as math;

import 'package:flutter/material.dart';

/// شبكة متجاوبة للنماذج: عمود واحد على الجوال، وأعمدة متجاورة
/// كلما اتسعت المساحة المتاحة، بحد أقصى [maxColumns].
class FormGrid extends StatelessWidget {
  final List<Widget> children;
  final double minItemWidth;
  final int maxColumns;
  final double spacing;
  final double runSpacing;

  const FormGrid({
    super.key,
    required this.children,
    this.minItemWidth = 360,
    this.maxColumns = 2,
    this.spacing = 16,
    this.runSpacing = 12,
  });

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final fit = ((width + spacing) / (minItemWidth + spacing)).floor();
        final columns = math.max(1, math.min(fit, maxColumns));
        // التقريب للأسفل يمنع نزول العنصر الأخير إلى سطر جديد بسبب الكسور
        final itemWidth =
            ((width - spacing * (columns - 1)) / columns).floorToDouble();

        return Wrap(
          spacing: spacing,
          runSpacing: runSpacing,
          children: [
            for (final child in children)
              SizedBox(width: itemWidth, child: child),
          ],
        );
      },
    );
  }
}
