import 'dart:io';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:screenshot/screenshot.dart';
import 'package:image_gallery_saver_plus/image_gallery_saver_plus.dart';
import 'package:intl/intl.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'osm_mini_map.dart';

class PreviewPage extends StatefulWidget {
  final String imagePath;
  final Position position;
  final String address;
  final String picName;

  const PreviewPage({
    super.key,
    required this.imagePath,
    required this.position,
    required this.address,
    required this.picName,
  });

  @override
  State<PreviewPage> createState() => _PreviewPageState();
}

class _PreviewPageState extends State<PreviewPage> {
  final ScreenshotController _screenshotController = ScreenshotController();
  bool _isSaving = false;
  late DateTime _captureTime;

  @override
  void initState() {
    super.initState();
    initializeDateFormatting('id_ID', null);
    _captureTime = DateTime.now(); // Captures the exact moment this screen opens
  }

  Future<void> _saveToGallery() async {
    setState(() => _isSaving = true);
    try {
      final imageBytes = await _screenshotController.capture(pixelRatio: 2.0);
      
      if (imageBytes != null) {
        final timeFormat = DateFormat('yyyyMMdd_HHmmss').format(_captureTime);
        final fileName = 'ABSEN_$timeFormat';
        
        final result = await ImageGallerySaverPlus.saveImage(
          imageBytes,
          quality: 100,
          name: fileName,
        );
        
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Foto berhasil disimpan ke galeri!')),
          );
          Navigator.of(context).pop(); // Go back to camera
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal menyimpan foto: $e')),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final timeStr = DateFormat('HH:mm:ss').format(_captureTime);
    final dateStr = DateFormat('dd MMMM yyyy', 'id_ID').format(_captureTime);

    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: InteractiveViewer(
                minScale: 1.0,
                maxScale: 3.0,
                child: Center(
                  child: Screenshot(
                    controller: _screenshotController,
                    child: Stack(
                      children: [
                        // The captured photo
                        Image.file(
                          File(widget.imagePath),
                          fit: BoxFit.cover,
                          width: double.infinity,
                          height: double.infinity,
                        ),

                        // Information Overlay Layout matching mockups
                        Positioned(
                          bottom: 20,
                          left: 20,
                          right: 20,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              // White box (Time & Logo)
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Image.asset(
                                      'assets/logo.png',
                                      width: 44,
                                      height: 44,
                                      errorBuilder: (context, error, stackTrace) => Container(
                                        width: 44, height: 44,
                                        decoration: BoxDecoration(
                                          color: Colors.blue.shade800,
                                          borderRadius: BorderRadius.circular(4),
                                        ),
                                        child: const Icon(Icons.business, color: Colors.white),
                                      ),
                                    ),
                                    Container(
                                      height: 36,
                                      width: 1.5,
                                      color: Colors.black26,
                                      margin: const EdgeInsets.symmetric(horizontal: 16),
                                    ),
                                    Text(
                                      DateFormat('HH.mm').format(_captureTime),
                                      style: const TextStyle(
                                        color: Colors.black,
                                        fontSize: 34,
                                        fontWeight: FontWeight.w600,
                                        letterSpacing: -0.5,
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 12),
                              // Dark box (Location details)
                              Container(
                                padding: const EdgeInsets.all(14),
                                decoration: BoxDecoration(
                                  color: const Color(0xFF1C1C1E).withOpacity(0.95),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: IntrinsicHeight(
                                  child: Row(
                                    crossAxisAlignment: CrossAxisAlignment.stretch,
                                    children: [
                                      // Blue vertical line
                                      Container(
                                        width: 3.5,
                                        decoration: BoxDecoration(
                                          color: const Color(0xFF3B82F6), // TailWind Blue 500 equivalent approx
                                          borderRadius: BorderRadius.circular(2),
                                        ),
                                        margin: const EdgeInsets.only(right: 16),
                                      ),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Text(
                                              DateFormat('EEEE, dd/MM/yyyy', 'id_ID').format(_captureTime),
                                              style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w500),
                                            ),
                                            const SizedBox(height: 6),
                                            Text(
                                              widget.address,
                                              style: const TextStyle(color: Colors.white, fontSize: 13, height: 1.3),
                                              maxLines: 2,
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                            const SizedBox(height: 6),
                                            Text(
                                              '${widget.position.latitude}, ${widget.position.longitude}',
                                              style: const TextStyle(color: Colors.white, fontSize: 13),
                                            ),
                                            const SizedBox(height: 8),
                                            Text(
                                              'PIC : ${widget.picName}',
                                              style: const TextStyle(color: Color(0xFFFFD700), fontSize: 16, fontWeight: FontWeight.w500),
                                            ),
                                          ],
                                        ),
                                      ),
                                      const SizedBox(width: 12),
                                      // Map
                                      Container(
                                        width: 86,
                                        height: 86,
                                        decoration: BoxDecoration(
                                          borderRadius: BorderRadius.circular(10),
                                          border: Border.all(color: const Color(0xFF7C98C4), width: 2), // slightly blueish border
                                        ),
                                        child: ClipRRect(
                                          borderRadius: BorderRadius.circular(8),
                                          child: OsmMiniMap(
                                            latitude: widget.position.latitude,
                                            longitude: widget.position.longitude,
                                            isStatic: true,
                                            size: 86.0,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),

            // Action Buttons
            Container(
              color: Colors.grey[900],
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
              child: Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _isSaving ? null : () => Navigator.pop(context),
                      icon: const Icon(Icons.refresh, color: Colors.white),
                      label: const Text('Ambil Ulang', style: TextStyle(color: Colors.white)),
                      style: OutlinedButton.styleFrom(
                        side: const BorderSide(color: Colors.white54),
                        padding: const EdgeInsets.symmetric(vertical: 14),
                      ),
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: _isSaving ? null : _saveToGallery,
                      icon: _isSaving 
                          ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                          : const Icon(Icons.save, color: Colors.white),
                      label: Text(_isSaving ? 'Menyimpan...' : 'Simpan', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.blue,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
