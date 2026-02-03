import 'package:flutter/material.dart';

/// Safe layout widgets to prevent overflow issues
class SafeLayoutWidgets {
  
  /// A safe Column that prevents overflow by using Flexible widgets
  static Widget safeColumn({
    required List<Widget> children,
    CrossAxisAlignment crossAxisAlignment = CrossAxisAlignment.start,
    MainAxisAlignment mainAxisAlignment = MainAxisAlignment.start,
    MainAxisSize mainAxisSize = MainAxisSize.min,
  }) {
    return Column(
      crossAxisAlignment: crossAxisAlignment,
      mainAxisAlignment: mainAxisAlignment,
      mainAxisSize: mainAxisSize,
      children: children.map((child) {
        // Wrap text widgets in Flexible to prevent overflow
        if (child is Text) {
          return Flexible(
            child: child,
          );
        }
        return child;
      }).toList(),
    );
  }

  /// A safe Row that prevents overflow by using Flexible widgets
  static Widget safeRow({
    required List<Widget> children,
    CrossAxisAlignment crossAxisAlignment = CrossAxisAlignment.start,
    MainAxisAlignment mainAxisAlignment = MainAxisAlignment.start,
    MainAxisSize mainAxisSize = MainAxisSize.min,
  }) {
    return Row(
      crossAxisAlignment: crossAxisAlignment,
      mainAxisAlignment: mainAxisAlignment,
      mainAxisSize: mainAxisSize,
      children: children.map((child) {
        // Wrap text widgets in Flexible to prevent overflow
        if (child is Text) {
          return Flexible(
            child: child,
          );
        }
        return child;
      }).toList(),
    );
  }

  /// A safe text widget that handles overflow gracefully
  static Widget safeText(
    String text, {
    TextStyle? style,
    int? maxLines,
    TextOverflow? overflow,
    TextAlign? textAlign,
  }) {
    return Flexible(
      child: Text(
        text,
        style: style,
        maxLines: maxLines ?? 1,
        overflow: overflow ?? TextOverflow.ellipsis,
        textAlign: textAlign,
      ),
    );
  }

  /// A safe container that prevents overflow
  static Widget safeContainer({
    required Widget child,
    EdgeInsetsGeometry? padding,
    EdgeInsetsGeometry? margin,
    Color? color,
    BoxDecoration? decoration,
    double? width,
    double? height,
  }) {
    return Container(
      width: width,
      height: height,
      padding: padding,
      margin: margin,
      color: color,
      decoration: decoration,
      child: SingleChildScrollView(
        child: child,
      ),
    );
  }

  /// A safe grid that adapts to screen size
  static Widget safeGrid({
    required List<Widget> children,
    int? crossAxisCount,
    double? childAspectRatio,
    double? crossAxisSpacing = 12,
    double? mainAxisSpacing = 12,
    EdgeInsetsGeometry? padding,
  }) {
    return LayoutBuilder(
      builder: (context, constraints) {
        int columns = crossAxisCount ?? 2;
        double aspectRatio = childAspectRatio ?? 0.75;

        // Responsive grid based on screen width
        if (constraints.maxWidth > 600) {
          columns = 3;
          aspectRatio = 0.8;
        }
        if (constraints.maxWidth > 900) {
          columns = 4;
          aspectRatio = 0.85;
        }

        return GridView.builder(
          padding: padding ?? const EdgeInsets.all(16),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: columns,
            crossAxisSpacing: crossAxisSpacing!,
            mainAxisSpacing: mainAxisSpacing!,
            childAspectRatio: aspectRatio,
          ),
          itemCount: children.length,
          itemBuilder: (context, index) => children[index],
        );
      },
    );
  }

  /// A safe card that prevents content overflow
  static Widget safeCard({
    required Widget child,
    EdgeInsetsGeometry? padding,
    EdgeInsetsGeometry? margin,
    Color? color,
    BoxDecoration? decoration,
    List<BoxShadow>? boxShadow,
    BorderRadius? borderRadius,
  }) {
    return Container(
      margin: margin,
      padding: padding ?? const EdgeInsets.all(12),
      decoration: decoration ?? BoxDecoration(
        color: color ?? Colors.white,
        borderRadius: borderRadius ?? BorderRadius.circular(12),
        boxShadow: boxShadow ?? [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: SingleChildScrollView(
        child: child,
      ),
    );
  }

  /// A safe button that prevents overflow
  static Widget safeButton({
    required VoidCallback? onPressed,
    required Widget child,
    ButtonStyle? style,
    EdgeInsetsGeometry? padding,
    double? minimumHeight,
  }) {
    return ElevatedButton(
      onPressed: onPressed,
      style: style ?? ElevatedButton.styleFrom(
        padding: padding ?? const EdgeInsets.symmetric(vertical: 8, horizontal: 16),
        minimumSize: Size(0, minimumHeight ?? 36),
      ),
      child: child,
    );
  }
}

/// Extension methods for safe layout handling
extension SafeLayoutExtension on Widget {
  /// Wrap widget in Flexible to prevent overflow
  Widget get flexible => Flexible(child: this);
  
  /// Wrap widget in Expanded to take available space
  Widget get expanded => Expanded(child: this);
  
  /// Wrap widget in SingleChildScrollView to handle overflow
  Widget get scrollable => SingleChildScrollView(child: this);
  
  /// Wrap widget in SafeArea to respect screen boundaries
  Widget get safeArea => SafeArea(child: this);
}






















