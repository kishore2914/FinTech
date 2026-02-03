import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_cropper/image_cropper.dart';
import 'dart:io';
import 'package:flutter/foundation.dart' show kIsWeb;

/// Screen for previewing and cropping profile images
class ImagePreviewCropScreen extends StatefulWidget {
  final String imagePath;

  const ImagePreviewCropScreen({
    super.key,
    required this.imagePath,
  });

  @override
  State<ImagePreviewCropScreen> createState() => _ImagePreviewCropScreenState();
}

class _ImagePreviewCropScreenState extends State<ImagePreviewCropScreen> {
  bool _isProcessing = false;
  File? _previewImage;

  @override
  void initState() {
    super.initState();
    _previewImage = File(widget.imagePath);
  }

  Future<void> _cropImage() async {
    if (_previewImage == null) return;

    // image_cropper only works on Android and iOS
    if (kIsWeb || (Platform.isWindows || Platform.isLinux || Platform.isMacOS)) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Image cropping is only available on Android and iOS devices. Using original image.'),
            backgroundColor: Colors.orange,
            duration: Duration(seconds: 3),
          ),
        );
        // Use original image on desktop/web
        Navigator.pop(context, widget.imagePath);
      }
      return;
    }

    setState(() {
      _isProcessing = true;
    });

    try {
      final croppedFile = await ImageCropper().cropImage(
        sourcePath: _previewImage!.path,
        aspectRatio: const CropAspectRatio(ratioX: 1, ratioY: 1), // Square crop for profile pictures
        uiSettings: [
          AndroidUiSettings(
            toolbarTitle: 'Crop Profile Picture',
            toolbarColor: const Color(0xFF6B46C1), // Purple theme
            toolbarWidgetColor: const Color(0xFFFFFFFF),
            initAspectRatio: CropAspectRatioPreset.square,
            lockAspectRatio: true,
            backgroundColor: Colors.black,
            activeControlsWidgetColor: const Color(0xFF6B46C1),
            dimmedLayerColor: Colors.black.withOpacity(0.8),
            cropFrameColor: const Color(0xFFFFFFFF),
            cropGridColor: Color(0xFFFFFFFF).withOpacity(0.5),
            cropFrameStrokeWidth: 2,
            cropGridStrokeWidth: 1,
          ),
          IOSUiSettings(
            title: 'Crop Profile Picture',
            aspectRatioLockEnabled: true,
            resetAspectRatioEnabled: false,
            hidesNavigationBar: false,
            doneButtonTitle: 'Done',
            cancelButtonTitle: 'Cancel',
            rotateButtonsHidden: false,
            rotateClockwiseButtonHidden: false,
          ),
        ],
        compressFormat: ImageCompressFormat.jpg,
        compressQuality: 90,
      );

      if (croppedFile != null) {
        setState(() {
          _isProcessing = false;
        });
        if (mounted) {
          Navigator.pop(context, croppedFile.path);
        }
      } else {
        setState(() {
          _isProcessing = false;
        });
      }
    } catch (e) {
      setState(() {
        _isProcessing = false;
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error cropping image: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  void _useOriginal() {
    if (mounted) {
      Navigator.pop(context, widget.imagePath);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        leading: IconButton(
          icon: const Icon(Icons.close, color: const Color(0xFFFFFFFF)),
          onPressed: () {
            Navigator.pop(context, null);
          },
        ),
        title: Text(
          'Preview & Crop',
          style: GoogleFonts.inter(
            color: const Color(0xFFFFFFFF),
            fontSize: 18,
            fontWeight: FontWeight.w600,
          ),
        ),
        centerTitle: true,
      ),
      body: _isProcessing
          ? const Center(
              child: CircularProgressIndicator(
                valueColor: AlwaysStoppedAnimation<Color>(Color(0xFF6B46C1)),
              ),
            )
          : Column(
              children: [
                // Preview Section
                Expanded(
                  child: Center(
                    child: _previewImage != null
                        ? Image.file(
                            _previewImage!,
                            fit: BoxFit.contain,
                          )
                        : const CircularProgressIndicator(),
                  ),
                ),
                // Action Buttons
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: Colors.grey[900],
                    borderRadius: const BorderRadius.only(
                      topLeft: Radius.circular(20),
                      topRight: Radius.circular(20),
                    ),
                  ),
                  child: SafeArea(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        // Crop Button (only on Android/iOS)
                        if (!kIsWeb && !Platform.isWindows && !Platform.isLinux && !Platform.isMacOS)
                          SizedBox(
                            width: double.infinity,
                            child: ElevatedButton(
                              onPressed: _cropImage,
                              style: ElevatedButton.styleFrom(
                                backgroundColor: const Color(0xFF6B46C1),
                                padding: const EdgeInsets.symmetric(vertical: 16),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  const Icon(Icons.crop, color: const Color(0xFFFFFFFF)),
                                  const SizedBox(width: 8),
                                  Text(
                                    'Crop Image',
                                    style: GoogleFonts.inter(
                                      color: const Color(0xFFFFFFFF),
                                      fontSize: 16,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        // Info message for desktop/web
                        if (kIsWeb || Platform.isWindows || Platform.isLinux || Platform.isMacOS)
                          Container(
                            padding: const EdgeInsets.all(12),
                            margin: const EdgeInsets.only(bottom: 12),
                            decoration: BoxDecoration(
                              color: Colors.orange.withOpacity(0.1),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: Colors.orange.withOpacity(0.3)),
                            ),
                            child: Row(
                              children: [
                                const Icon(Icons.info_outline, color: Colors.orange, size: 20),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    'Cropping is only available on mobile devices. You can use the original image.',
                                    style: GoogleFonts.inter(
                                      color: Colors.orange.shade700,
                                      fontSize: 12,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        const SizedBox(height: 12),
                        // Use Original Button
                        SizedBox(
                          width: double.infinity,
                          child: OutlinedButton(
                            onPressed: _useOriginal,
                            style: OutlinedButton.styleFrom(
                              side: const BorderSide(
                                color: Color(0xFF6B46C1),
                                width: 2,
                              ),
                              padding: const EdgeInsets.symmetric(vertical: 16),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                            child: Text(
                              'Use Original',
                              style: GoogleFonts.inter(
                                color: const Color(0xFF6B46C1),
                                fontSize: 16,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
    );
  }
}

