import 'package:flutter/material.dart';

/// Utility class to prevent overflow issues across the app
class OverflowPrevention {
  
  /// Check if a widget will cause overflow and provide suggestions
  static void checkForOverflow(BuildContext context, Widget widget) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      // This is a placeholder for overflow detection
      // In a real implementation, you would use RenderObject inspection
      debugPrint('Overflow check completed for widget: ${widget.runtimeType}');
    });
  }

  /// Create a responsive text widget that handles overflow
  static Widget responsiveText(
    String text, {
    TextStyle? style,
    int? maxLines,
    TextOverflow? overflow,
    TextAlign? textAlign,
    double? maxWidth,
  }) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final effectiveMaxWidth = maxWidth ?? constraints.maxWidth;
        return Container(
          width: effectiveMaxWidth,
          child: Text(
            text,
            style: style,
            maxLines: maxLines,
            overflow: overflow ?? TextOverflow.ellipsis,
            textAlign: textAlign,
          ),
        );
      },
    );
  }

  /// Create a responsive button that adapts to available space
  static Widget responsiveButton({
    required VoidCallback? onPressed,
    required Widget child,
    ButtonStyle? style,
    EdgeInsetsGeometry? padding,
    double? minHeight,
    double? maxWidth,
  }) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final effectiveMaxWidth = maxWidth ?? constraints.maxWidth;
        final effectiveMinHeight = minHeight ?? 36.0;
        
        return ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: effectiveMaxWidth,
            minHeight: effectiveMinHeight,
          ),
          child: ElevatedButton(
            onPressed: onPressed,
            style: style,
            child: child,
          ),
        );
      },
    );
  }

  /// Create a responsive grid that adapts to screen size
  static Widget responsiveGrid({
    required List<Widget> children,
    int? crossAxisCount,
    double? childAspectRatio,
    double? crossAxisSpacing = 12,
    double? mainAxisSpacing = 12,
    EdgeInsetsGeometry? padding,
    double? maxHeight,
  }) {
    return LayoutBuilder(
      builder: (context, constraints) {
        int columns = crossAxisCount ?? 2;
        double aspectRatio = childAspectRatio ?? 0.75;
        double effectiveMaxHeight = maxHeight ?? constraints.maxHeight;

        // Responsive grid based on screen width
        if (constraints.maxWidth > 600) {
          columns = 3;
          aspectRatio = 0.8;
        }
        if (constraints.maxWidth > 900) {
          columns = 4;
          aspectRatio = 0.85;
        }

        return ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: effectiveMaxHeight,
          ),
          child: GridView.builder(
            padding: padding ?? const EdgeInsets.all(16),
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: columns,
              crossAxisSpacing: crossAxisSpacing,
              mainAxisSpacing: mainAxisSpacing,
              childAspectRatio: aspectRatio,
            ),
            itemCount: children.length,
            itemBuilder: (context, index) => children[index],
          ),
        );
      },
    );
  }

  /// Create a safe column that prevents overflow
  static Widget safeColumn({
    required List<Widget> children,
    CrossAxisAlignment crossAxisAlignment = CrossAxisAlignment.start,
    MainAxisAlignment mainAxisAlignment = MainAxisAlignment.start,
    MainAxisSize mainAxisSize = MainAxisSize.min,
    EdgeInsetsGeometry? padding,
    double? maxHeight,
  }) {
    return Container(
      padding: padding,
      constraints: maxHeight != null ? BoxConstraints(maxHeight: maxHeight) : null,
      child: SingleChildScrollView(
        child: Column(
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
        ),
      ),
    );
  }

  /// Create a safe row that prevents overflow
  static Widget safeRow({
    required List<Widget> children,
    CrossAxisAlignment crossAxisAlignment = CrossAxisAlignment.start,
    MainAxisAlignment mainAxisAlignment = MainAxisAlignment.start,
    MainAxisSize mainAxisSize = MainAxisSize.min,
    EdgeInsetsGeometry? padding,
    double? maxWidth,
  }) {
    return Container(
      padding: padding,
      constraints: maxWidth != null ? BoxConstraints(maxWidth: maxWidth) : null,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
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
        ),
      ),
    );
  }

  /// Create a responsive card that adapts to content
  static Widget responsiveCard({
    required Widget child,
    EdgeInsetsGeometry? padding,
    EdgeInsetsGeometry? margin,
    Color? color,
    BoxDecoration? decoration,
    List<BoxShadow>? boxShadow,
    BorderRadius? borderRadius,
    double? maxHeight,
    double? maxWidth,
  }) {
    return Container(
      margin: margin,
      padding: padding ?? const EdgeInsets.all(12),
      constraints: BoxConstraints(
        maxHeight: maxHeight ?? double.infinity,
        maxWidth: maxWidth ?? double.infinity,
      ),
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

  /// Validate layout constraints to prevent overflow
  static bool validateConstraints(BoxConstraints constraints, Widget widget) {
    // This is a simplified validation
    // In a real implementation, you would use RenderObject inspection
    return constraints.maxWidth > 0 && constraints.maxHeight > 0;
  }

  /// Get responsive font size based on screen size
  static double getResponsiveFontSize(BuildContext context, double baseFontSize) {
    final screenWidth = MediaQuery.of(context).size.width;
    
    if (screenWidth < 400) {
      return baseFontSize * 0.8; // Smaller screens
    } else if (screenWidth < 600) {
      return baseFontSize * 0.9; // Medium screens
    } else if (screenWidth < 900) {
      return baseFontSize; // Large screens
    } else {
      return baseFontSize * 1.1; // Extra large screens
    }
  }

  /// Get responsive padding based on screen size
  static EdgeInsets getResponsivePadding(BuildContext context, EdgeInsets basePadding) {
    final screenWidth = MediaQuery.of(context).size.width;
    
    if (screenWidth < 400) {
      return EdgeInsets.all(basePadding.left * 0.7); // Smaller screens
    } else if (screenWidth < 600) {
      return EdgeInsets.all(basePadding.left * 0.8); // Medium screens
    } else if (screenWidth < 900) {
      return basePadding; // Large screens
    } else {
      return EdgeInsets.all(basePadding.left * 1.2); // Extra large screens
    }
  }
}






















