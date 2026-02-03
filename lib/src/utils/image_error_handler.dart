import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';

class ImageErrorHandler {
  static void initialize() {
    // Set up global error handling for image loading
    FlutterError.onError = (FlutterErrorDetails details) {
      if (details.exception.toString().contains('mock-storage') ||
          details.exception.toString().contains('example.com') ||
          details.exception.toString().contains('Failed host lookup') ||
          details.exception.toString().contains('No such host is known')) {
        // Suppress mock URL errors completely
        debugPrint('🚫 BLOCKED mock URL error: ${details.exception}');
        return;
      }
      // Let other errors through
      FlutterError.presentError(details);
    };
  }

  static Widget buildSafeImage({
    String? imageUrl,
    double? width,
    double? height,
    BoxFit fit = BoxFit.cover,
    Widget? placeholder,
    Widget? errorWidget,
  }) {
    // If no URL or empty URL, show placeholder
    if (imageUrl == null || imageUrl.isEmpty) {
      return _buildPlaceholder(width, height, placeholder);
    }

    // Block ALL mock URLs immediately - more comprehensive check
    if (imageUrl.contains('mock-storage') || 
        imageUrl.contains('example.com') ||
        imageUrl.contains('localhost') ||
        imageUrl.contains('mock-') ||
        imageUrl.contains('test-') ||
        imageUrl.contains('demo-') ||
        imageUrl.contains('fake-')) {
      debugPrint('🚫 BLOCKED mock URL: $imageUrl');
      return _buildErrorWidget(width, height, errorWidget);
    }

    return Image.network(
      imageUrl,
      width: width,
      height: height,
      fit: fit,
      loadingBuilder: (context, child, loadingProgress) {
        if (loadingProgress == null) return child;
        return _buildLoadingWidget(width, height);
      },
      errorBuilder: (context, error, stackTrace) {
        debugPrint('🚫 Image load error: $error');
        return _buildErrorWidget(width, height, errorWidget);
      },
    );
  }

  static Widget _buildPlaceholder(double? width, double? height, Widget? placeholder) {
    if (placeholder != null) return placeholder;
    
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: Colors.grey.shade200,
        borderRadius: BorderRadius.circular(8),
      ),
      child: const Icon(
        Icons.image,
        color: Colors.grey,
        size: 48,
      ),
    );
  }

  static Widget _buildLoadingWidget(double? width, double? height) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: Colors.grey.shade100,
        borderRadius: BorderRadius.circular(8),
      ),
      child: const Center(
        child: CircularProgressIndicator(
          strokeWidth: 2,
          valueColor: AlwaysStoppedAnimation<Color>(Colors.grey),
        ),
      ),
    );
  }

  static Widget _buildErrorWidget(double? width, double? height, Widget? errorWidget) {
    if (errorWidget != null) return errorWidget;
    
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: Colors.grey.shade100,
        borderRadius: BorderRadius.circular(8),
      ),
      child: const Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.broken_image,
            color: Colors.grey,
            size: 32,
          ),
          SizedBox(height: 4),
          Text(
            'Image unavailable',
            style: TextStyle(
              color: Colors.grey,
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }
}