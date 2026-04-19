import re

filepath = r'c:\Users\RADITYA\one_chronos\chronos_app\lib\attendance_camera_page.dart'
with open(filepath, 'r', encoding='utf-8') as f:
    text = f.read()

# 1. Remove FFMPEG imports
text = re.sub(r"import 'package:ffmpeg_kit_flutter_new_min_gpl/ffmpeg_kit.dart';[\r\n]+", "", text)
text = re.sub(r"import 'package:ffmpeg_kit_flutter_new_min_gpl/return_code.dart';[\r\n]+", "", text)

# 2. Add GlobalKey for RepaintBoundary
if "final _boundaryKey = GlobalKey();" not in text:
    text = text.replace("class _AttendanceCameraPageState extends State<AttendanceCameraPage> with TickerProviderStateMixin, WidgetsBindingObserver {", 
                       "class _AttendanceCameraPageState extends State<AttendanceCameraPage> with TickerProviderStateMixin, WidgetsBindingObserver {\n  final _boundaryKey = GlobalKey();")

# 3. Update Camera Preview layout:
# Replace AspectRatio(3/4) with AspectRatio(1 / controller.aspect_ratio) and add RepaintBoundary
old_camera_layout = """                      child: AspectRatio(
                        aspectRatio: 3 / 4,
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(36),
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              // Camera Preview
                              if (_cameraController != null && _cameraController!.value.isInitialized)
                                FittedBox(
                                  fit: BoxFit.cover,
                                  child: SizedBox(
                                    width: _cameraController!.value.previewSize?.height ?? 3,
                                    height: _cameraController!.value.previewSize?.width ?? 4,
                                    child: CameraPreview(_cameraController!),
                                  ),
                                )
                              else
                                Container(color: Colors.black87),
                              
                              // Information Overlay
                              _buildOverlay(),
                            ],
                          ),
                        ),
                      ),"""

new_camera_layout = """                      child: AspectRatio(
                        aspectRatio: (_cameraController != null && _cameraController!.value.isInitialized) 
                            ? (1 / _cameraController!.value.aspectRatio) 
                            : (3 / 4),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(36),
                          child: RepaintBoundary(
                            key: _boundaryKey,
                            child: Stack(
                              fit: StackFit.expand,
                              children: [
                                // Camera Preview
                                if (_cameraController != null && _cameraController!.value.isInitialized)
                                  CameraPreview(_cameraController!)
                                else
                                  Container(color: Colors.black87),
                                
                                // Information Overlay (Posisi tetap)
                                Positioned.fill(
                                  child: _buildOverlay(),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),"""

text = text.replace(old_camera_layout, new_camera_layout)

# 4. Remove _processAndSavePhoto and _processVideoWithWatermark, rewrite _takePicture and _stopAndSaveRecording
old_take_picture = """  Future<void> _processAndSavePhoto(String imagePath) async {"""
# We'll use regex to delete _processAndSavePhoto entirely till _takePicture
text = re.sub(r"  Future<void> _processAndSavePhoto\(String imagePath\) async \{.*?  Future<void> _takePicture\(\) async \{", "  Future<void> _takePicture() async {", text, flags=re.DOTALL)

# Rewrite _takePicture
old_take_pic_body = """    if (_cameraController == null || !_cameraController!.value.isInitialized) return;
    if (_currentPosition == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Lokasi belum ditemukan, harap tunggu.')));
      return;
    }
    setState(() => _isTakingPicture = true);
    try {
      final XFile image = await _cameraController!.takePicture();
      setState(() {
        _lastMediaPath = image.path;
        _isLastMediaVideo = false;
      });
      if (!mounted) return;
      await _processAndSavePhoto(image.path);
    } catch (e) {
      debugPrint("Error taking picture: $e");
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Gagal mengambil foto: $e')));
      if (mounted) setState(() => _isTakingPicture = false);
    }
  }"""

import datetime
new_take_pic_body = """    if (_cameraController == null || !_cameraController!.value.isInitialized) return;
    if (_currentPosition == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Lokasi belum ditemukan, harap tunggu.')));
      return;
    }
    setState(() => _isTakingPicture = true);
    try {
      // Tunggu sebentar untuk pastikan frame siap
      await Future.delayed(const Duration(milliseconds: 100));
      
      final boundary = _boundaryKey.currentContext?.findRenderObject() as ui.RenderRepaintBoundary?;
      if (boundary == null) throw Exception("Sistem tidak dapat merender frame kamera.");

      final image = await boundary.toImage(pixelRatio: 3.0); // Kualitas lebih tinggi
      final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
      final pngBytes = byteData!.buffer.asUint8List();

      final timeFormat = DateFormat('yyyyMMdd_HHmmss').format(DateTime.now());
      final fileName = 'CHRONOS_$timeFormat';
      
      await ImageGallerySaverPlus.saveImage(pngBytes, quality: 100, name: fileName);

      final tempDir = Directory.systemTemp;
      final tempFile = File('${tempDir.path}/$fileName.png');
      await tempFile.writeAsBytes(pngBytes);

      if (mounted) {
        setState(() {
          _lastMediaPath = tempFile.path;
          _isLastMediaVideo = false;
        });
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Foto validasi absensi berhasil disimpan!')));
      }
    } catch (e) {
      debugPrint("Error taking picture: $e");
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Gagal mengambil foto: $e')));
    } finally {
      if (mounted) setState(() => _isTakingPicture = false);
    }
  }"""

text = text.replace(old_take_pic_body, new_take_pic_body)

# 5. Remove _processVideoWithWatermark entirely
text = re.sub(r"  /// Process recorded video with FFmpeg watermark overlay.*?  String _formatRecordingTime", "  String _formatRecordingTime", text, flags=re.DOTALL)

# 6. Simplify _stopAndSaveRecording to just save RAW
# We will use regex to find _stopAndSaveRecording and replace its block
old_stop_recording = """  Future<void> _stopAndSaveRecording() async {
    if (_cameraController == null || !_cameraController!.value.isInitialized) return;

    _recordingTimer?.cancel();
    setState(() {
      _isRecordingVideo = false;
    });

    try {
      final XFile video = await _cameraController!.stopVideoRecording();
      final rawPath = video.path;

      // Check if template has video watermark enabled
      if (_selectedTemplate != null && _selectedTemplate!.showVideoWatermark) {
        await _processVideoWithWatermark(rawPath);
      } else {
        // Save raw video to gallery
        await ImageGallerySaverPlus.saveFile(rawPath);
        setState(() {
          _lastMediaPath = rawPath;
          _isLastMediaVideo = true;
        });
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Video berhasil disimpan ke galeri!')),
          );
        }
      }
    } catch (e) {
      debugPrint("Error stopping video recording: $e");
    } finally {
      if (mounted) setState(() => _recordingSeconds = 0);
    }
  }"""

new_stop_recording = """  Future<void> _stopAndSaveRecording() async {
    if (_cameraController == null || !_cameraController!.value.isInitialized) return;

    _recordingTimer?.cancel();
    setState(() {
      _isRecordingVideo = false;
    });

    try {
      final XFile video = await _cameraController!.stopVideoRecording();
      final rawPath = video.path;

      // Save raw video to gallery as "video biasan"
      // (Berdasarkan instruksi: hasil video normal + stabil karena EIS bawaan)
      await ImageGallerySaverPlus.saveFile(rawPath);
      
      setState(() {
        _lastMediaPath = rawPath;
        _isLastMediaVideo = true;
      });
      
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Video biasan berhasil disimpan!')),
        );
      }
    } catch (e) {
      debugPrint("Error stopping video recording: $e");
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error saving video: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _recordingSeconds = 0);
    }
  }"""

text = text.replace(old_stop_recording, new_stop_recording)

# 7. Also make sure to replace out the rendering text references from UI
# "Merender Watermark Video..." -> just remove process video loader check
text = text.replace("if (_isTakingPicture || _isProcessingVideo)", "if (_isTakingPicture)")
text = text.replace("_isProcessingVideo ? \"Merender Watermark Video...\" : \"Sedang Memproses & Menyimpan...\"", "\"Sedang Memproses & Menyimpan Foto...\"")
text = text.replace("_isProcessingVideo ? \"Proses FFmpeg sedang berjalan\" : \"Harap tunggu sebentar\"", "\"Mengambil frame repainter\"")

# Delete the unused var
text = re.sub(r"  bool _isProcessingVideo = false;[\r\n]+", "", text)


# Add import 'package:flutter/rendering.dart'; if we need it, but ui is available via dart:ui as ui and RenderRepaintBoundary is in flutter/rendering.dart
if "import 'package:flutter/rendering.dart';" not in text:
    text = text.replace("import 'package:flutter/material.dart';", "import 'package:flutter/material.dart';\nimport 'package:flutter/rendering.dart';")

with open(filepath, 'w', encoding='utf-8') as f:
    f.write(text)

print("Done Refactoring!")
