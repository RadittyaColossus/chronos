import os

filepath = r"c:\Users\RADITYA\one_chronos\chronos_app\lib\attendance_camera_page.dart"
with open(filepath, "r", encoding="utf-8") as f:
    lines = f.readlines()

new_lines = lines[:327]

new_code = """  // Format the dashed border for TTD
  Widget _buildDashedBox() {
    return CustomPaint(
      painter: _DashedRectPainter(color: Colors.white.withOpacity(0.2)),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: const Center(child: Text("TTD Teknisi", style: TextStyle(color: Colors.white54, fontSize: 11))),
      ),
    );
  }

  Widget _buildOverlay(DateTime time) {
    return Positioned(
      bottom: 24,
      left: 16,
      right: 16,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          // Dark Glass Card
          Container(
            margin: const EdgeInsets.only(top: 20),
            padding: const EdgeInsets.fromLTRB(16, 24, 16, 16),
            decoration: BoxDecoration(
              color: const Color(0xFF1C1C1E).withOpacity(0.85),
              borderRadius: BorderRadius.circular(16),
              boxShadow: [
                BoxShadow(color: Colors.black.withOpacity(0.2), blurRadius: 10, offset: const Offset(0, 4)),
              ],
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(
                  child: Container(
                    decoration: const BoxDecoration(
                      border: Border(left: BorderSide(color: Color(0xFF2A5EE8), width: 3)),
                    ),
                    padding: const EdgeInsets.only(left: 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                         Text(DateFormat('EEEE, dd/MM/yyyy', 'id_ID').format(time), style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w500)),
                         const SizedBox(height: 4),
                         Text(_currentAddress, style: const TextStyle(color: Colors.white, fontSize: 11, height: 1.3), maxLines: 2),
                         const SizedBox(height: 4),
                         Text(_currentPosition != null ? '${_currentPosition!.latitude}, ${_currentPosition!.longitude}' : 'Mencari...', style: const TextStyle(color: Colors.white, fontSize: 11)),
                         const SizedBox(height: 4),
                         Row(
                           children: [
                             const Icon(Icons.cloud, color: Colors.white, size: 12),
                             const SizedBox(width: 4),
                             Text(_weatherStatus, style: const TextStyle(color: Colors.white, fontSize: 11)),
                           ],
                         ),
                         const SizedBox(height: 8),
                         Text('PIC : ${_dynamicFieldValues['PIC'] ?? 'Guest User'}', style: const TextStyle(color: Color(0xFFEADB29), fontSize: 12, fontWeight: FontWeight.bold)),
                         const SizedBox(height: 12),
                         _buildDashedBox(),
                      ]
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                // MAP Button
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                  decoration: BoxDecoration(
                    border: Border.all(color: Colors.white.withOpacity(0.2)),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    children: const [
                      Icon(Icons.alt_route_rounded, color: Colors.white, size: 14),
                      SizedBox(width: 4),
                      Text("MAP", style: TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w600)),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // Floating Time Badge
          Positioned(
            top: 0,
            left: 16,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(8),
                boxShadow: [
                  BoxShadow(color: Colors.black.withOpacity(0.1), blurRadius: 8, offset: const Offset(0, 4)),
                ],
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: const Color(0xFF4A80F0),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: const Icon(Icons.calendar_month, color: Colors.white, size: 14),
                  ),
                  const SizedBox(width: 12),
                  Container(width: 1, height: 16, color: Colors.grey.shade300),
                  const SizedBox(width: 12),
                  Text(DateFormat('HH.mm').format(time), style: const TextStyle(color: Colors.black, fontWeight: FontWeight.w700, fontSize: 16)),
                  const SizedBox(width: 6),
                ],
              ),
            ),
          )
        ],
      ),
    );
  }

  Future<void> _processAndSavePhoto(String imagePath) async {
    final screenshotController = ScreenshotController();
    final captureTime = _currentTime;

    const double targetWidth = 1080;
    const double targetHeight = 1440;

    final overlayWidget = Container(
      width: targetWidth,
      height: targetHeight,
      color: Colors.black,
      child: Stack(
        children: [
          Positioned.fill(
            child: Image.file(
              File(imagePath),
              fit: BoxFit.cover,
            ),
          ),
          _buildOverlay(captureTime),
        ],
      ),
    );

    try {
      final imageBytes = await screenshotController.captureFromLongWidget(
        overlayWidget,
        delay: const Duration(milliseconds: 300),
        context: context,
        pixelRatio: 1.0,
        constraints: const BoxConstraints(
          maxWidth: targetWidth,
          maxHeight: targetHeight,
        ),
      );

      final timeFormat = DateFormat('yyyyMMdd_HHmmss').format(captureTime);
      final fileName = 'CHRONOS_$timeFormat';
      
      await ImageGallerySaverPlus.saveImage(imageBytes, quality: 100, name: fileName);
      
      final tempDir = Directory.systemTemp;
      final tempFile = File('${tempDir.path}/$fileName.png');
      await tempFile.writeAsBytes(imageBytes);

      if (mounted) {
        setState(() => _lastMediaPath = tempFile.path);
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Foto Standar berhasil disimpan!')));
      }
    } catch (e) {
      debugPrint("Error standardizing photo: $e");
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Gagal standarisasi foto: $e')));
    } finally {
      if (mounted) setState(() => _isTakingPicture = false);
    }
  }

  Future<void> _takePicture() async {
    if (_cameraController == null || !_cameraController!.value.isInitialized) return;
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
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(backgroundColor: Color(0xFFF4F6F9), body: Center(child: CircularProgressIndicator(color: Colors.blue)));
    }

    return Scaffold(
      backgroundColor: const Color(0xFFF4F6F9),
      body: SafeArea(
        bottom: false,
        child: Stack(
          children: [
            Column(
              children: [
                // Header
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          const Icon(Icons.inventory_2_outlined, size: 36, color: Colors.black87),
                          const SizedBox(width: 12),
                          const Text("Chronos", style: TextStyle(fontSize: 26, fontWeight: FontWeight.w400, color: Colors.black87)),
                        ],
                      ),
                      const CircleAvatar(
                        radius: 18,
                        backgroundColor: Color(0xFFEADB29),
                        child: Icon(Icons.person, color: Colors.black54, size: 24),
                      )
                    ],
                  ),
                ),
                
                // Camera Card
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 24),
                    child: Center(
                      child: AspectRatio(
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
                              _buildOverlay(_currentTime),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 120), // Bottom nav space
              ],
            ),
            
            // Top Left Yellow Tag
            Positioned(
              top: 150, // Avoid header collision
              left: 0,
              child: Container(
                width: 18,
                height: 54,
                decoration: const BoxDecoration(
                  color: Color(0xFFEADB29),
                  borderRadius: BorderRadius.only(
                    topRight: Radius.circular(8),
                    bottomRight: Radius.circular(8),
                  ),
                ),
              ),
            ),
            
            // Custom Bottom Navigation
            Positioned(
              bottom: 0,
              left: 0,
              right: 0,
              child: SafeArea(
                top: false, // only pad for bottom system bar
                child: Container(
                  height: 100, // Fixed height space above safe area bottom
                  child: Stack(
                    clipBehavior: Clip.none, // Allow FAB to pop out
                    children: [
                      Positioned(
                        bottom: 0,
                        left: 0,
                        right: 0,
                        child: Container(
                          height: 70, // Actual blue bar height
                          decoration: const BoxDecoration(
                            color: Color(0xFF2A5EE8),
                            borderRadius: BorderRadius.only(
                              topLeft: Radius.circular(36),
                              topRight: Radius.circular(36),
                            ),
                          ),
                          padding: const EdgeInsets.only(left: 32, right: 120), // reserve space for FAB
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              IconButton(icon: const Icon(Icons.grid_view_rounded, color: Colors.white, size: 30), onPressed: () {}),
                              IconButton(icon: const Icon(Icons.location_on, color: Colors.white, size: 30), onPressed: () {}),
                              IconButton(icon: const Icon(Icons.folder, color: Colors.white, size: 30), onPressed: () {}),
                            ],
                          ),
                        ),
                      ),
                      // Yellow FAB
                      Positioned(
                        right: 24,
                        bottom: 25, // Pop above blue bar
                        child: GestureDetector(
                          onTap: _isTakingPicture ? null : _takePicture,
                          child: Container(
                            width: 80,
                            height: 80,
                            decoration: BoxDecoration(
                              color: const Color(0xFFEADB29),
                              shape: BoxShape.circle,
                              border: Border.all(color: const Color(0xFFF4F6F9), width: 8), // Match white bg
                            ),
                            child: _isTakingPicture 
                                ? const Padding(padding: EdgeInsets.all(16), child: CircularProgressIndicator(color: Colors.white))
                                : const SizedBox.shrink(),
                          ),
                        ),
                      )
                    ],
                  ),
                ),
              ),
            )
          ],
        ),
      ),
    );
  }
}

class _DashedRectPainter extends CustomPainter {
  final Color color;
  _DashedRectPainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    double dashWidth = 5, dashSpace = 5, startX = 0;
    final paint = Paint()..color = color..strokeWidth = 1..style = PaintingStyle.stroke;
    
    // Top
    while (startX < size.width) {
      canvas.drawLine(Offset(startX, 0), Offset(startX + dashWidth, 0), paint);
      startX += dashWidth + dashSpace;
    }
    // Bottom
    startX = 0;
    while (startX < size.width) {
      canvas.drawLine(Offset(startX, size.height), Offset(startX + dashWidth, size.height), paint);
      startX += dashWidth + dashSpace;
    }
    // Left
    double startY = 0;
    while (startY < size.height) {
      canvas.drawLine(Offset(0, startY), Offset(0, startY + dashWidth), paint);
      startY += dashWidth + dashSpace;
    }
    // Right
    startY = 0;
    while (startY < size.height) {
      canvas.drawLine(Offset(size.width, startY), Offset(size.width, startY + dashWidth), paint);
      startY += dashWidth + dashSpace;
    }
  }

  @override
  bool shouldRepaint(CustomPainter oldDelegate) => false;
}
"""

new_lines.append(new_code)

with open(filepath, "w", encoding="utf-8") as f:
    f.writelines(new_lines)
