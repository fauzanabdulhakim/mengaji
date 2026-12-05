import 'package:flutter/widgets.dart';
import 'package:mengaji/core/responsive/layout_tokens.dart';

/// Pembungkus reusable yang memusatkan konten dan membatasi lebar maksimum
/// agar tampilan tidak melar ekstrem pada layar tablet 7"–11".
class ResponsiveContainer extends StatelessWidget {
  final Widget child;
  final double maxWidth;
  final EdgeInsetsGeometry? padding;
  final AlignmentGeometry alignment;

  const ResponsiveContainer({
    super.key,
    required this.child,
    this.maxWidth = LayoutTokens.maxContentWidth,
    this.padding,
    this.alignment = Alignment.topCenter,
  });

  @override
  Widget build(BuildContext context) {
    Widget content = ConstrainedBox(
      constraints: BoxConstraints(maxWidth: maxWidth),
      child: child,
    );
    if (padding != null) {
      content = Padding(padding: padding!, child: content);
    }
    return Align(alignment: alignment, child: content);
  }
}

/// Tata letak dua panel adaptif (*Supporting Pane* / *2-Column*) yang secara
/// otomatis menampilkan 2 kolom saat lebar tersedia >= [breakpoint], dan
/// kembali menjadi 1 kolom vertikal pada layar lebih sempit.
class AdaptiveTwoPane extends StatelessWidget {
  final Widget primary;
  final Widget secondary;
  final double breakpoint;
  final double spacing;
  final double? primaryWidth;
  final double? secondaryWidth;
  final int primaryFlex;
  final int secondaryFlex;
  final CrossAxisAlignment rowCrossAxisAlignment;

  const AdaptiveTwoPane({
    super.key,
    required this.primary,
    required this.secondary,
    this.breakpoint = 840,
    this.spacing = 24,
    this.primaryWidth,
    this.secondaryWidth,
    this.primaryFlex = 1,
    this.secondaryFlex = 1,
    this.rowCrossAxisAlignment = CrossAxisAlignment.start,
  });

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth >= breakpoint) {
          final Widget leftWidget = primaryWidth != null
              ? SizedBox(width: primaryWidth, child: primary)
              : Expanded(flex: primaryFlex, child: primary);

          final Widget rightWidget = secondaryWidth != null
              ? SizedBox(width: secondaryWidth, child: secondary)
              : Expanded(flex: secondaryFlex, child: secondary);

          return Row(
            crossAxisAlignment: rowCrossAxisAlignment,
            children: [
              leftWidget,
              SizedBox(width: spacing),
              rightWidget,
            ],
          );
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            primary,
            SizedBox(height: spacing * 0.75),
            secondary,
          ],
        );
      },
    );
  }
}
