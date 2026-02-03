import 'package:flutter/material.dart';

/// A wrapper widget that prevents overflow issues across the entire app
class OverflowSafeWrapper extends StatelessWidget {
  final Widget child;
  final bool enableDebugging;
  
  const OverflowSafeWrapper({
    super.key,
    required this.child,
    this.enableDebugging = false,
  });

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        if (enableDebugging) {
          debugPrint('OverflowSafeWrapper: Available space - ${constraints.maxWidth}x${constraints.maxHeight}');
        }
        
        return SingleChildScrollView(
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minHeight: constraints.maxHeight,
              minWidth: constraints.maxWidth,
            ),
            child: child,
          ),
        );
      },
    );
  }
}

/// A safe container that prevents overflow
class SafeContainer extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry? padding;
  final EdgeInsetsGeometry? margin;
  final Color? color;
  final BoxDecoration? decoration;
  final double? maxHeight;
  final double? maxWidth;
  final bool enableScroll;
  
  const SafeContainer({
    super.key,
    required this.child,
    this.padding,
    this.margin,
    this.color,
    this.decoration,
    this.maxHeight,
    this.maxWidth,
    this.enableScroll = true,
  });

  @override
  Widget build(BuildContext context) {
    Widget content = Container(
      padding: padding,
      margin: margin,
      color: color,
      decoration: decoration,
      constraints: BoxConstraints(
        maxHeight: maxHeight ?? double.infinity,
        maxWidth: maxWidth ?? double.infinity,
      ),
      child: child,
    );

    if (enableScroll) {
      content = SingleChildScrollView(child: content);
    }

    return content;
  }
}

/// A safe column that prevents overflow
class SafeColumn extends StatelessWidget {
  final List<Widget> children;
  final CrossAxisAlignment crossAxisAlignment;
  final MainAxisAlignment mainAxisAlignment;
  final MainAxisSize mainAxisSize;
  final EdgeInsetsGeometry? padding;
  final double? maxHeight;
  
  const SafeColumn({
    super.key,
    required this.children,
    this.crossAxisAlignment = CrossAxisAlignment.start,
    this.mainAxisAlignment = MainAxisAlignment.start,
    this.mainAxisSize = MainAxisSize.min,
    this.padding,
    this.maxHeight,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      constraints: maxHeight != null ? BoxConstraints(maxHeight: maxHeight!) : null,
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: crossAxisAlignment,
          mainAxisAlignment: mainAxisAlignment,
          mainAxisSize: mainAxisSize,
          children: children.map((child) {
            // Wrap text widgets in Flexible to prevent overflow
            if (child is Text) {
              return Flexible(child: child);
            }
            return child;
          }).toList(),
        ),
      ),
    );
  }
}

/// A safe row that prevents overflow
class SafeRow extends StatelessWidget {
  final List<Widget> children;
  final CrossAxisAlignment crossAxisAlignment;
  final MainAxisAlignment mainAxisAlignment;
  final MainAxisSize mainAxisSize;
  final EdgeInsetsGeometry? padding;
  final double? maxWidth;
  
  const SafeRow({
    super.key,
    required this.children,
    this.crossAxisAlignment = CrossAxisAlignment.start,
    this.mainAxisAlignment = MainAxisAlignment.start,
    this.mainAxisSize = MainAxisSize.min,
    this.padding,
    this.maxWidth,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      constraints: maxWidth != null ? BoxConstraints(maxWidth: maxWidth!) : null,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          crossAxisAlignment: crossAxisAlignment,
          mainAxisAlignment: mainAxisAlignment,
          mainAxisSize: mainAxisSize,
          children: children.map((child) {
            // Wrap text widgets in Flexible to prevent overflow
            if (child is Text) {
              return Flexible(child: child);
            }
            return child;
          }).toList(),
        ),
      ),
    );
  }
}

/// A safe text widget that handles overflow
class SafeText extends StatelessWidget {
  final String text;
  final TextStyle? style;
  final int? maxLines;
  final TextOverflow? overflow;
  final TextAlign? textAlign;
  final double? maxWidth;
  
  const SafeText(
    this.text, {
    super.key,
    this.style,
    this.maxLines,
    this.overflow,
    this.textAlign,
    this.maxWidth,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: maxWidth != null ? BoxConstraints(maxWidth: maxWidth!) : null,
      child: Text(
        text,
        style: style,
        maxLines: maxLines ?? 1,
        overflow: overflow ?? TextOverflow.ellipsis,
        textAlign: textAlign,
      ),
    );
  }
}

/// A safe button that prevents overflow
class SafeButton extends StatelessWidget {
  final VoidCallback? onPressed;
  final Widget child;
  final ButtonStyle? style;
  final EdgeInsetsGeometry? padding;
  final double? minHeight;
  final double? maxHeight;
  final double? maxWidth;
  
  const SafeButton({
    super.key,
    required this.onPressed,
    required this.child,
    this.style,
    this.padding,
    this.minHeight,
    this.maxHeight,
    this.maxWidth,
  });

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: BoxConstraints(
        minHeight: minHeight ?? 36,
        maxHeight: maxHeight ?? double.infinity,
        maxWidth: maxWidth ?? double.infinity,
      ),
      child: ElevatedButton(
        onPressed: onPressed,
        style: style,
        child: child,
      ),
    );
  }
}

/// Extension methods for easy overflow prevention
extension OverflowPreventionExtension on Widget {
  /// Wrap widget in OverflowSafeWrapper
  Widget get overflowSafe => OverflowSafeWrapper(child: this);
  
  /// Wrap widget in SafeContainer
  Widget get safeContainer => SafeContainer(child: this);
  
  /// Wrap widget in Flexible
  Widget get flexible => Flexible(child: this);
  
  /// Wrap widget in Expanded
  Widget get expanded => Expanded(child: this);
  
  /// Wrap widget in SingleChildScrollView
  Widget get scrollable => SingleChildScrollView(child: this);
}






















