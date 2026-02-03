import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class ProductImageViewerScreen extends StatefulWidget {
  final String imageUrl;
  final String? productName;
  final List<String>? imageUrls; // For multiple images (carousel)
  final int initialIndex;

  const ProductImageViewerScreen({
    super.key,
    required this.imageUrl,
    this.productName,
    this.imageUrls,
    this.initialIndex = 0,
  });

  @override
  State<ProductImageViewerScreen> createState() => _ProductImageViewerScreenState();
}

class _ProductImageViewerScreenState extends State<ProductImageViewerScreen> {
  late PageController _pageController;
  late int _currentIndex;
  final TransformationController _transformationController = TransformationController();
  double _currentScale = 1.0;

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.initialIndex;
    _pageController = PageController(initialPage: widget.initialIndex);
    _transformationController.addListener(() {
      final scale = _transformationController.value.getMaxScaleOnAxis();
      setState(() {
        _currentScale = scale;
      });
    });
  }

  @override
  void dispose() {
    _pageController.dispose();
    _transformationController.dispose();
    super.dispose();
  }

  void _resetZoom() {
    _transformationController.value = Matrix4.identity();
    setState(() {
      _currentScale = 1.0;
    });
  }

  void _toggleZoom(TapDownDetails details) {
    if (_currentScale > 1.0) {
      // If zoomed in, zoom out
      _resetZoom();
    } else {
      // If zoomed out, zoom in to 2x at the tap position
      final newScale = 2.0;
      final RenderBox? renderBox = context.findRenderObject() as RenderBox?;
      if (renderBox != null) {
        final size = renderBox.size;
        final position = renderBox.globalToLocal(details.globalPosition);
        final x = -position.dx * (newScale - 1);
        final y = -position.dy * (newScale - 1);
        
        _transformationController.value = Matrix4.identity()
          ..translate(x, y)
          ..scale(newScale);
        
        setState(() {
          _currentScale = newScale;
        });
      }
    }
  }

  List<String> get _images {
    if (widget.imageUrls != null && widget.imageUrls!.isNotEmpty) {
      return widget.imageUrls!;
    }
    return [widget.imageUrl];
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black.withOpacity(0.5),
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.close, color: const Color(0xFFFFFFFF)),
          onPressed: () => Navigator.pop(context),
        ),
        title: widget.productName != null
            ? Text(
                widget.productName!,
                style: GoogleFonts.inter(
                  color: const Color(0xFFFFFFFF),
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              )
            : null,
        actions: [
          IconButton(
            icon: const Icon(Icons.zoom_out_map, color: const Color(0xFFFFFFFF)),
            onPressed: _resetZoom,
            tooltip: 'Reset Zoom',
          ),
        ],
      ),
      body: Stack(
        children: [
          // Image viewer with zoom
          PageView.builder(
            controller: _pageController,
            itemCount: _images.length,
            onPageChanged: (index) {
              setState(() {
                _currentIndex = index;
                _resetZoom(); // Reset zoom when changing images
              });
            },
            itemBuilder: (context, index) {
              return GestureDetector(
                onDoubleTapDown: _toggleZoom,
                child: InteractiveViewer(
                  transformationController: _transformationController,
                  minScale: 0.5,
                  maxScale: 4.0,
                  panEnabled: true,
                  scaleEnabled: true,
                  child: Center(
                    child: Image.network(
                      _images[index],
                      fit: BoxFit.contain,
                      loadingBuilder: (context, child, loadingProgress) {
                        if (loadingProgress == null) return child;
                        return Center(
                          child: CircularProgressIndicator(
                            value: loadingProgress.expectedTotalBytes != null
                                ? loadingProgress.cumulativeBytesLoaded /
                                    loadingProgress.expectedTotalBytes!
                                : null,
                            valueColor: const AlwaysStoppedAnimation<Color>(Colors.white),
                          ),
                        );
                      },
                      errorBuilder: (context, error, stackTrace) {
                        return Container(
                          color: Colors.grey.shade900,
                          child: Center(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                  Icons.error_outline,
                                  size: 64,
                                  color: Color(0xFFFFFFFF).withOpacity(0.54),
                                ),
                                const SizedBox(height: 16),
                                Text(
                                  'Failed to load image',
                                  style: GoogleFonts.inter(
                                    color: Color(0xFFFFFFFF).withOpacity(0.54),
                                    fontSize: 16,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ),
              );
            },
          ),
          
          // Image indicators (if multiple images)
          if (_images.length > 1)
            Positioned(
              bottom: 40,
              left: 0,
              right: 0,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(_images.length, (index) {
                  return Container(
                    margin: const EdgeInsets.symmetric(horizontal: 4),
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: index == _currentIndex
                          ? Colors.white
                          : Colors.white.withOpacity(0.4),
                    ),
                  );
                }),
              ),
            ),
          
          // Image counter (if multiple images)
          if (_images.length > 1)
            Positioned(
              top: MediaQuery.of(context).padding.top + 60,
              right: 16,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: Colors.black.withOpacity(0.6),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  '${_currentIndex + 1} / ${_images.length}',
                  style: GoogleFonts.inter(
                    color: const Color(0xFFFFFFFF),
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

