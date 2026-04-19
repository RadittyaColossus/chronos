import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:camera/camera.dart';
import 'package:screenshot/screenshot.dart';
import 'package:image_gallery_saver_plus/image_gallery_saver_plus.dart';
import 'package:geolocator/geolocator.dart';
import 'package:geocoding/geocoding.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:intl/intl.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:sensors_plus/sensors_plus.dart';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'preview_page.dart';
import 'osm_mini_map.dart';
import 'models/template_model.dart';
import 'models/template_api_service.dart';
import 'template_gallery_page.dart';
import 'services/video_watermark_service.dart';
import 'services/image_watermark_service.dart';
import 'connectivity_test_page.dart';
import 'package:open_filex/open_filex.dart';

class AttendanceCameraPage extends StatefulWidget {
  const AttendanceCameraPage({super.key});

  @override
  State<AttendanceCameraPage> createState() => _AttendanceCameraPageState();
}

class _AttendanceCameraPageState extends State<AttendanceCameraPage> with TickerProviderStateMixin, WidgetsBindingObserver {
  final _boundaryKey = GlobalKey();
  final _overlayBoundaryKey = GlobalKey(); // Separate key for overlay-only capture
  CameraController? _cameraController;
  List<CameraDescription>? _cameras;
  
  Position? _currentPosition;
  String _currentAddress = "Mencari lokasi...";
  
  bool _isLoading = true;
  bool _isTakingPicture = false;
  bool _isProcessingVideo = false;
  double _processingProgress = 0.0;

  Map<String, String> _dynamicFieldValues = {};
  String _weatherStatus = "Mencari cuaca...";

  late Timer _syncTimer; // NEW: Timer for auto-syncing templates from API

  bool _isToolbarOpen = false;

  List<List<Offset>> _signatureStrokes = [];
  List<Offset> _currentStroke = [];

  int _selectedCameraIndex = 0;
  bool _isVideoMode = false;
  bool _isRecordingVideo = false;
  String? _lastMediaPath;
  bool _isLastMediaVideo = false;
  FlashMode _flashMode = FlashMode.off;

  // Hold-to-record animation
  AnimationController? _holdAnimController;
  
  // Recording duration timer
  Timer? _recordingTimer;
  int _recordingSeconds = 0;

  StreamSubscription<AccelerometerEvent>? _accelSubscription;
  int _deviceOrientation = 0;

  // Template System — loaded from Golang API
  CameraTemplate? _selectedTemplate;
  List<CameraTemplate> _templates = [];
  String? _manualTemplateId; // Set when user picks a template manually

  // Fallback template if API is unreachable
  static final CameraTemplate _defaultTemplate = CameraTemplate(
    id: 'default',
    name: 'Default',
    accentColor: '#3B82F6',
    boxColor: '#1C1C1E',
    picColor: '#FFD700',
    showMap: true,
  );

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    initializeDateFormatting('id_ID', null);

    // Hold-to-record circular progress (matches Flutter longPress threshold ~500ms)
    _holdAnimController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 500),
    );

    // Template Auto-Sync Timer (Every 10 seconds)
    _syncTimer = Timer.periodic(const Duration(seconds: 10), (timer) {
      if (mounted && !_isTakingPicture) {
        _loadTemplatesFromApi(isAutoSync: true); 
      }
    });

    _initSensors();
    _selectedTemplate = _defaultTemplate; // Temporary until API responds
    _initializeAppData();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Auto-stop recording when app is closed/paused/detached
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached ||
        state == AppLifecycleState.inactive) {
      if (_isRecordingVideo) {
        _stopAndSaveRecording();
      }
    }
  }

  void _initSensors() {
    _accelSubscription = accelerometerEventStream().listen((AccelerometerEvent event) {
      int newOrientation = _deviceOrientation;
      if (event.y > 6) {
        newOrientation = 0; // Portrait Up
      } else if (event.y < -6) {
        newOrientation = 2; // Portrait Down
      } else if (event.x > 6) {
        newOrientation = 3; // Landscape Left (Top goes left)
      } else if (event.x < -6) {
        newOrientation = 1; // Landscape Right (Top goes right)
      }

      if (newOrientation != _deviceOrientation && mounted) {
        setState(() {
          _deviceOrientation = newOrientation;
        });
      }
    });
  }

  Future<void> _initializeAppData() async {
    await _requestPermissions();
    await _loadTemplatesFromApi();
    await _initLocations();
    await _initCamera();
    
    if (mounted) {
      setState(() {
        _isLoading = false;
      });
    }
  }

  /// Fetch templates from Golang API and select the active one
  Future<void> _loadTemplatesFromApi({bool isAutoSync = false}) async {
    try {
      final fetched = await TemplateApiService.fetchAllTemplates();
      if (fetched.isNotEmpty && mounted) {
        setState(() {
          _templates = fetched;
          // If user manually selected a template, keep it (but refresh its data)
          if (_manualTemplateId != null) {
            final manual = fetched.firstWhere(
              (t) => t.id == _manualTemplateId,
              orElse: () => fetched.firstWhere((t) => t.isActive, orElse: () => fetched.first),
            );
            _selectedTemplate = manual;
          } else {
            // Use the active template, or fallback to the first one
            _selectedTemplate = fetched.firstWhere(
              (t) => t.isActive,
              orElse: () => fetched.first,
            );
          }
        });
        if (!isAutoSync) debugPrint('✅ Loaded ${fetched.length} templates from API');
      } else if (!isAutoSync) {
        debugPrint('⚠️ No templates from API, using default');
        setState(() {
          _templates = [_defaultTemplate];
          _selectedTemplate = _defaultTemplate;
        });
      }
    } catch (e) {
      if (!isAutoSync) debugPrint('❌ Failed to load templates: $e');
      if (!isAutoSync) {
        setState(() {
          _templates = [_defaultTemplate];
          _selectedTemplate = _defaultTemplate;
        });
      }
    }
  }

  Future<void> _requestPermissions() async {
    await [
      Permission.camera,
      Permission.location,
      Permission.storage,
      Permission.microphone,
    ].request();
  }

  Future<void> _initLocations() async {
    bool serviceEnabled;
    LocationPermission permission;

    serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      setState(() => _currentAddress = "GPS tidak aktif");
      return;
    }

    permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) {
        setState(() => _currentAddress = "Izin lokasi ditolak");
        return;
      }
    }
    
    if (permission == LocationPermission.deniedForever) {
      setState(() => _currentAddress = "Izin lokasi ditolak permanen");
      return;
    }

    try {
      Position position = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high
      ).timeout(const Duration(seconds: 5), onTimeout: () {
        throw Exception("Gagal mendapatkan lokasi (timeout)");
      });
      setState(() {
        _currentPosition = position;
      });
      await _getAddressFromLatLng(position);
      await _fetchWeather(position);
    } catch (e) {
      setState(() => _currentAddress = "Gagal mendapatkan lokasi");
    }
  }

  Future<void> _fetchWeather(Position pos) async {
    try {
      final res = await http.get(Uri.parse('https://api.open-meteo.com/v1/forecast?latitude=${pos.latitude}&longitude=${pos.longitude}&current_weather=true')).timeout(const Duration(seconds: 5));
      if (res.statusCode == 200) {
        final data = jsonDecode(res.body);
        final temp = data['current_weather']['temperature'];
        final wind = data['current_weather']['windspeed'];
        setState(() {
          _weatherStatus = "Temp: $temp°C, Wind: $wind km/h";
        });
      } else {
        setState(() {
          _weatherStatus = "Cuaca gagal dimuat";
        });
      }
    } catch (e) {
      debugPrint("Failed to fetch weather: $e");
      if (mounted) {
        setState(() {
          _weatherStatus = "Cuaca gagal dimuat";
        });
      }
    }
  }

  Future<void> _getAddressFromLatLng(Position position) async {
    try {
      List<Placemark> placemarks = await placemarkFromCoordinates(
          position.latitude, position.longitude).timeout(const Duration(seconds: 5), onTimeout: () {
        throw Exception("Gagal geocoding (timeout)");
      });

      if (placemarks.isNotEmpty) {
        Placemark place = placemarks[0];
        setState(() {
          _currentAddress =
              '${place.street}, ${place.subLocality}, ${place.locality}, ${place.postalCode}, ${place.country}';
        });
      }
    } catch (e) {
      setState(() => _currentAddress = "Gagal mengambil alamat");
    }
  }

  Future<void> _switchCamera() async {
    if (_cameras == null || _cameras!.isEmpty) return;
    _selectedCameraIndex = (_selectedCameraIndex + 1) % _cameras!.length;
    await _initCameraWithIndex(_selectedCameraIndex);
  }

  Future<void> _initCameraWithIndex(int index) async {
    if (_cameraController != null) {
      await _cameraController!.dispose();
    }
    _cameraController = CameraController(
      _cameras![index],
      ResolutionPreset.max, // Set to max for highest possible quality (native quality)
      enableAudio: true,
    );
    try {
      await _cameraController!.initialize();
      // Re-apply the current flash mode to the newly initialized controller
      await _cameraController!.setFlashMode(_flashMode);
      if (mounted) setState(() {});
    } catch(e) {
      debugPrint("Failed to initialize camera: $e");
    }
  }

  Future<void> _initCamera() async {
    try {
      _cameras = await availableCameras();
      if (_cameras != null && _cameras!.isNotEmpty) {
        await _initCameraWithIndex(_selectedCameraIndex);
      }
    } catch (e) {
      debugPrint("Error initializing camera: $e");
    }
  }


  String _formatRecordingTime(int totalSeconds) {
    final m = (totalSeconds ~/ 60).toString().padLeft(2, '0');
    final s = (totalSeconds % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  bool _isHolding = false;

  /// Long press starts (finger held > duration threshold) -> start recording
  void _onLongPressStart(LongPressStartDetails details) {
    if (_isTakingPicture || _isRecordingVideo) return;
    _isHolding = true;
    _startRecording();
  }

  /// Finger lifts after long press -> stop recording & save
  void _onLongPressEnd(LongPressEndDetails details) {
    _isHolding = false;
    _holdAnimController?.reset();
    if (_isRecordingVideo) {
      _stopAndSaveRecording();
    }
  }

  /// Long press cancelled (finger dragged away)
  void _onLongPressCancel() {
    _isHolding = false;
    _holdAnimController?.reset();
  }

  /// Quick tap (< threshold) -> take photo
  void _onTapCapture() {
    if (_isTakingPicture) return;
    if (_isRecordingVideo) {
      _stopAndSaveRecording();
      return;
    }
    _takePicture();
  }

  /// Finger touches down -> start the ring animation
  void _onTapDownCapture(TapDownDetails details) {
    if (_isTakingPicture) return;
    _holdAnimController?.forward(from: 0.0);
  }

  /// Tap cancelled (finger moved away quickly)
  void _onTapCancelCapture() {
    _holdAnimController?.reset();
  }

  Future<void> _startRecording() async {
    if (_cameraController == null || !_cameraController!.value.isInitialized) return;
    try {
      await _cameraController!.startVideoRecording();
      if (mounted) {
        setState(() {
          _isRecordingVideo = true;
          _recordingSeconds = 0;
        });
      }
      _recordingTimer = Timer.periodic(const Duration(seconds: 1), (t) {
        if (mounted) setState(() => _recordingSeconds++);
      });
    } catch (e) {
      debugPrint("Error starting video recording: $e");
    }
  }

  /// Capture the overlay widget as a transparent PNG file for FFmpeg merge
  Future<String?> _captureOverlayAsPng() async {
    try {
      final boundary = _overlayBoundaryKey.currentContext?.findRenderObject() as RenderRepaintBoundary?;
      if (boundary == null) {
        debugPrint('⚠️ Overlay boundary not found, skipping watermark');
        return null;
      }

      // Capture at 2x pixel ratio for good quality without being too heavy
      final image = await boundary.toImage(pixelRatio: 2.0);
      final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
      if (byteData == null) return null;

      final pngBytes = byteData.buffer.asUint8List();
      final tempDir = await getTemporaryDirectory();
      final overlayFile = File('${tempDir.path}/chronos_overlay_${DateTime.now().millisecondsSinceEpoch}.png');
      await overlayFile.writeAsBytes(pngBytes);

      debugPrint('✅ Overlay captured: ${overlayFile.path} (${pngBytes.length} bytes)');
      return overlayFile.path;
    } catch (e) {
      debugPrint('❌ Failed to capture overlay: $e');
      return null;
    }
  }

  Future<void> _stopAndSaveRecording() async {
    if (_cameraController == null || !_cameraController!.value.isInitialized) return;

    _recordingTimer?.cancel();
    setState(() {
      _isRecordingVideo = false;
    });

    try {
      final XFile video = await _cameraController!.stopVideoRecording();
      final rawPath = video.path;

      // Show processing overlay
      setState(() {
        _isProcessingVideo = true;
        _processingProgress = 0.0;
      });

      // Step 1: Capture overlay as transparent PNG
      final overlayPngPath = await _captureOverlayAsPng();

      if (overlayPngPath != null) {
        // Step 2: Merge video + watermark via FFmpeg
        debugPrint('🎬 Starting FFmpeg watermark merge...');
        final watermarkedPath = await VideoWatermarkService.applyWatermark(
          videoPath: rawPath,
          overlayPngPath: overlayPngPath,
        );

        if (watermarkedPath != null) {
          // Step 3: Save watermarked video to gallery
          await ImageGallerySaverPlus.saveFile(watermarkedPath);
          setState(() {
            _lastMediaPath = watermarkedPath;
            _isLastMediaVideo = true;
          });
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('✅ Video + watermark berhasil disimpan!')),
            );
          }
        } else {
          // FFmpeg failed — save raw video as fallback
          debugPrint('⚠️ FFmpeg failed, saving raw video as fallback');
          await ImageGallerySaverPlus.saveFile(rawPath);
          setState(() {
            _lastMediaPath = rawPath;
            _isLastMediaVideo = true;
          });
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('⚠️ Video disimpan tanpa watermark (processing gagal)')),
            );
          }
        }
      } else {
        // Overlay capture failed — save raw video
        await ImageGallerySaverPlus.saveFile(rawPath);
        setState(() {
          _lastMediaPath = rawPath;
          _isLastMediaVideo = true;
        });
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Video disimpan (tanpa watermark)')),
          );
        }
      }
    } catch (e) {
      debugPrint("Error stopping video recording: $e");
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error saving video: $e')),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _recordingSeconds = 0;
          _isProcessingVideo = false;
          _processingProgress = 0.0;
        });
      }
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _holdAnimController?.dispose();
    _recordingTimer?.cancel();
    _accelSubscription?.cancel();
    _syncTimer.cancel();
    // Auto-stop recording on dispose (app killed, page navigated away)
    if (_isRecordingVideo && _cameraController != null && _cameraController!.value.isRecordingVideo) {
      _cameraController!.stopVideoRecording().then((video) {
        ImageGallerySaverPlus.saveFile(video.path);
        debugPrint('Auto-saved video on dispose: ${video.path}');
      }).catchError((e) {
        debugPrint('Error auto-saving video on dispose: $e');
      });
    }
    _cameraController?.dispose();
    super.dispose();
  }

  Future<void> _toggleFlash() async {
    if (_cameraController == null || !_cameraController!.value.isInitialized) return;
    FlashMode nextMode;
    switch (_flashMode) {
      case FlashMode.off: nextMode = FlashMode.torch; break;
      case FlashMode.torch: nextMode = FlashMode.off; break;
      // In case it's in another state
      case FlashMode.always: nextMode = FlashMode.off; break;
      case FlashMode.auto: nextMode = FlashMode.off; break;
      default: nextMode = FlashMode.off;
    }
    try {
      await _cameraController!.setFlashMode(nextMode);
      setState(() => _flashMode = nextMode);
    } catch(e) {
      debugPrint("Failed to set flash: $e");
    }
  }

  Icon _getFlashIcon() {
    switch (_flashMode) {
      case FlashMode.off: return const Icon(Icons.flash_off);
      case FlashMode.torch: return const Icon(Icons.flash_on);
      case FlashMode.always: return const Icon(Icons.flash_on);
      case FlashMode.auto: return const Icon(Icons.flash_auto);
      default: return const Icon(Icons.flash_off);
    }
  }

  void _showEditPICDialog() {
    TextEditingController picController = TextEditingController(text: _dynamicFieldValues['PIC'] ?? '');
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text("Edit PIC", style: TextStyle(fontWeight: FontWeight.bold)),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          content: TextField(
            controller: picController,
            decoration: InputDecoration(
              hintText: "Masukkan Nama PIC",
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide: BorderSide.none,
              ),
              filled: true,
              fillColor: Colors.grey[100],
              contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text("Batal", style: TextStyle(color: Colors.grey, fontWeight: FontWeight.w600)),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF2A5EE8),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                elevation: 0,
              ),
              onPressed: () {
                setState(() {
                  _dynamicFieldValues['PIC'] = picController.text;
                });
                Navigator.pop(context);
              },
              child: const Text("Simpan", style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
            ),
          ],
        );
      }
    );
  }


  void _openTemplateGallery() async {
    final CameraTemplate? selected = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => TemplateGalleryPage(currentTemplate: _selectedTemplate),
      ),
    );
    if (selected != null && mounted) {
      setState(() {
        _selectedTemplate = selected;
        _manualTemplateId = selected.id;
      });
    }
  }

  // Interactive Signature Pad
  Widget _buildDashedBox() {
    return GestureDetector(
      onPanStart: (details) {
        setState(() {
          _currentStroke = [details.localPosition];
          _signatureStrokes.add(_currentStroke);
        });
      },
      onPanUpdate: (details) {
        setState(() {
          _currentStroke.add(details.localPosition);
        });
      },
      child: CustomPaint(
        painter: _DashedRectPainter(color: Colors.white.withOpacity(0.2)),
        foregroundPainter: _SignaturePainter(strokes: _signatureStrokes),
        child: Container(
          width: double.infinity,
          height: 60,
          color: Colors.transparent, // required to catch pan gestures
          child: Stack(
            children: [
              if (_signatureStrokes.isEmpty)
                const Center(child: Text("TTD Teknisi\n(Tulis disini)", textAlign: TextAlign.center, style: TextStyle(color: Colors.white54, fontSize: 11))),
              if (_signatureStrokes.isNotEmpty)
                Positioned(
                  right: 4, top: 4,
                  child: GestureDetector(
                    onTap: () => setState(() => _signatureStrokes.clear()),
                    child: const Icon(Icons.close, color: Colors.white54, size: 16),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildOverlay() {
    return StreamBuilder<DateTime>(
      stream: Stream.periodic(const Duration(seconds: 1), (_) => DateTime.now()),
      builder: (context, snapshot) {
        final time = snapshot.data ?? DateTime.now();
        return _buildOverlayContent(time);
      }
    );
  }

  Widget _buildOverlayContent(DateTime time) {
    if (_selectedTemplate == null) return const SizedBox.shrink();
    final t = _selectedTemplate!;

    // Scaling logic: Admin editor mockup is exactly 360px wide.
    // In actual app preview (3/4 ratio), we calculate a scale factor
    // based on current screen width against that 360px reference.
    return LayoutBuilder(
      builder: (context, constraints) {
        final double scale = constraints.maxWidth / 360.0;
        
        return Stack(
          clipBehavior: Clip.none,
          children: [
            // 1. Custom Text Boxes
            for (var ct in t.customTexts)
              _buildCustomText(ct, scale),

            // 2. Header (Logo + Time)
            if (t.showLogo || t.showTimestamp)
              _buildHeader(t, time, scale),

            // 3. Body (Metadata Box)
            _buildBody(t, time, scale),
          ],
        );
      }
    );
  }

  Widget _buildCustomText(Map<String, dynamic> ct, double scale) {
    return Positioned(
      left: (ct['x'] ?? 0).toDouble() * scale,
      top: (ct['y'] ?? 0).toDouble() * scale,
      child: Transform.rotate(
        angle: (ct['rotation'] ?? 0) * (3.14159 / 180.0),
        child: Container(
          padding: (ct['hasBackground'] ?? false) 
            ? const EdgeInsets.symmetric(horizontal: 10, vertical: 6) 
            : EdgeInsets.zero,
          decoration: (ct['hasBackground'] ?? false)
              ? BoxDecoration(
                  color: _colorFromHex(_selectedTemplate!.boxColor).withOpacity(_selectedTemplate!.boxOpacity),
                  borderRadius: BorderRadius.circular(8),
                )
              : null,
          child: Text(
            ct['text'] ?? '',
            style: TextStyle(
              color: _colorFromHex(ct['color'] ?? '#FFFFFF'),
              fontSize: (ct['fontSize'] ?? 14).toDouble() * scale,
              fontWeight: (ct['isBold'] ?? false) ? FontWeight.bold : FontWeight.normal,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHeader(CameraTemplate t, DateTime time, double scale) {
    final x = (t.headerPos['x'] ?? 16).toDouble() * scale;
    final y = (t.headerPos['y'] ?? 16).toDouble() * scale;
    final rot = (t.headerPos['rotation'] ?? 0).toDouble();

    return Positioned(
      left: x,
      top: y,
      child: Transform.rotate(
        angle: rot * (3.14159 / 180.0),
        child: Container(
          padding: EdgeInsets.symmetric(horizontal: 10 * scale, vertical: 6 * scale),
          decoration: BoxDecoration(
            color: t.textColor == '#000000' ? Colors.grey[200] : Colors.white,
            borderRadius: BorderRadius.circular(6 * scale),
            boxShadow: [
              BoxShadow(color: Colors.black.withOpacity(0.1), blurRadius: 4 * scale, offset: Offset(0, 2 * scale)),
            ],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (t.showLogo) ...[
                Container(
                  width: 34 * scale, height: 34 * scale,
                  alignment: Alignment.center,
                  child: t.logoUrl.isNotEmpty
                      ? _buildLogoWidget(t.logoUrl, scale)
                      : Icon(Icons.business, color: t.getAccentColor(), size: 24 * scale),
                ),
                if (t.showTimestamp) 
                  Container(
                    width: 1, height: 24 * scale,
                    color: Colors.black.withOpacity(0.2),
                    margin: EdgeInsets.symmetric(horizontal: 10 * scale),
                  ),
              ],
              if (t.showTimestamp)
                Text(
                  DateFormat('HH.mm').format(time),
                  style: TextStyle(
                    color: Colors.black,
                    fontWeight: FontWeight.w600,
                    fontSize: 26 * scale,
                    letterSpacing: -1.0 * scale,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildLogoWidget(String url, double scale) {
    if (url.startsWith('data:image')) {
      final base64String = url.split(',').last;
      return Image.memory(base64Decode(base64String), width: 34 * scale, height: 34 * scale, fit: BoxFit.contain);
    }
    return Image.network(url, width: 34 * scale, height: 34 * scale, fit: BoxFit.contain);
  }

  Widget _buildBody(CameraTemplate t, DateTime time, double scale) {
    final x = (t.bodyPos['x'] ?? 16).toDouble() * scale;
    final y = (t.bodyPos['y'] ?? 340).toDouble() * scale;
    final rot = (t.bodyPos['rotation'] ?? 0).toDouble();

    return Positioned(
      left: x,
      top: y,
      child: Transform.rotate(
        angle: rot * (3.14159 / 180.0),
        child: Container(
          width: 328 * scale, // based on mockup 360 - 32 paddings
          padding: EdgeInsets.all(10 * scale),
          decoration: BoxDecoration(
            color: t.getBoxColor(),
            borderRadius: BorderRadius.circular(8 * scale),
            boxShadow: [
              BoxShadow(color: Colors.black.withOpacity(0.2), blurRadius: 8 * scale, offset: Offset(0, 4 * scale)),
            ],
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Accent line
              Container(
                width: 3 * scale,
                height: 60 * scale,
                margin: EdgeInsets.only(right: 10 * scale),
                decoration: BoxDecoration(
                  color: t.getAccentColor(),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              
              // Metadata
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (t.showTimestamp)
                      Text(DateFormat('EEEE, dd/MM/yyyy', 'id_ID').format(time), 
                        style: TextStyle(color: t.getTextColor(), fontSize: 10 * scale, fontWeight: FontWeight.w500)),
                    
                    if (t.showAddress) ...[
                      const SizedBox(height: 2),
                      Text(_currentAddress, 
                        style: TextStyle(color: t.getTextColor(), fontSize: 10 * scale, height: 1.3), maxLines: 2),
                    ],

                    if (t.showCoordinates) ...[
                      const SizedBox(height: 2),
                      Text(_currentPosition != null ? '${_currentPosition!.latitude}, ${_currentPosition!.longitude}' : 'Mencari...', 
                        style: TextStyle(color: t.getTextColor(), fontSize: 10 * scale)),
                    ],

                    if (t.showWeather) ...[
                      const SizedBox(height: 2),
                      Row(
                        children: [
                          Icon(Icons.cloud, color: t.getTextColor(), size: 10 * scale),
                          SizedBox(width: 4 * scale),
                          Text(_weatherStatus, style: TextStyle(color: t.getTextColor(), fontSize: 10 * scale)),
                        ],
                      ),
                    ],

                    // PIC and Dynamic Fields
                    if (t.showPIC && t.dynamicFields.isEmpty) ...[
                      const SizedBox(height: 6),
                      Text('PIC : ${_dynamicFieldValues['PIC'] ?? 'Guest User'}', 
                        style: TextStyle(color: t.getPicColor(), fontSize: 12 * scale, fontWeight: FontWeight.w500)),
                    ],

                    for (var fld in t.dynamicFields) ...[
                      const SizedBox(height: 2),
                      Text('${fld['label']} : ${_dynamicFieldValues[fld['key']] ?? '-'}', 
                        style: TextStyle(color: t.getPicColor(), fontSize: 12 * scale, fontWeight: FontWeight.w500)),
                    ],

                    if (t.showSignature) ...[
                      const SizedBox(height: 10),
                      _buildDashedBox(),
                    ],
                  ],
                ),
              ),

              // Map
              if (t.showMap) ...[
                Padding(
                  padding: EdgeInsets.only(left: 10 * scale),
                  child: _currentPosition != null
                    ? OsmMiniMap(
                        latitude: _currentPosition!.latitude,
                        longitude: _currentPosition!.longitude,
                        size: 70 * scale,
                      )
                    : Container(
                    width: 70 * scale,
                    height: 70 * scale,
                    decoration: BoxDecoration(
                      border: Border.all(color: Colors.white.withOpacity(0.1)),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Center(child: Icon(Icons.map, color: Colors.white24, size: 20)),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Color _colorFromHex(String hexColor) {
    hexColor = hexColor.toUpperCase().replaceAll('#', '');
    if (hexColor.length == 6) hexColor = 'FF$hexColor';
    return Color(int.parse(hexColor, radix: 16));
  }

  Future<void> _takePicture() async {
    if (_cameraController == null || !_cameraController!.value.isInitialized) return;
    if (_currentPosition == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Lokasi belum ditemukan, harap tunggu.')));
      return;
    }
    setState(() {
       _isTakingPicture = true;
       _isProcessingVideo = true; // Reusing the processing overlay
       _processingProgress = 0.0;
    });
    try {
      // 1. Capture native high-quality photo
      final XFile photo = await _cameraController!.takePicture();
      final rawPath = photo.path;

      // 2. Capture overlay as transparent PNG
      final overlayPngPath = await _captureOverlayAsPng();

      if (overlayPngPath != null) {
        // 3. Merge photo + watermark via FFmpeg
        debugPrint('📸 Starting FFmpeg image watermark merge...');
        final watermarkedPath = await ImageWatermarkService.applyWatermark(
          imagePath: rawPath,
          overlayPngPath: overlayPngPath,
        );

        if (watermarkedPath != null) {
          // 4. Save to gallery
          await ImageGallerySaverPlus.saveFile(watermarkedPath);
          
          if (mounted) {
            setState(() {
              _lastMediaPath = watermarkedPath;
              _isLastMediaVideo = false;
            });
            ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Foto validasi absensi (Kualitas Tinggi) berhasil disimpan!')));
          }
        } else {
             // Fallback to saving raw if ffmpeg fails
             await ImageGallerySaverPlus.saveFile(rawPath);
             if (mounted) {
               setState(() {
                 _lastMediaPath = rawPath;
                 _isLastMediaVideo = false;
               });
               ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Foto disimpan tanpa watermark (Peringatan Sistem)')));
             }
        }
      } else {
         // Fallback to saving raw if overlay fails
         await ImageGallerySaverPlus.saveFile(rawPath);
         if (mounted) {
           setState(() {
             _lastMediaPath = rawPath;
             _isLastMediaVideo = false;
           });
           ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Foto disimpan tanpa watermark (Peringatan Sistem)')));
         }
      }

    } catch (e) {
      debugPrint("Error taking picture: $e");
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Gagal mengambil foto: $e')));
    } finally {
      if (mounted) {
        setState(() {
           _isTakingPicture = false;
           _isProcessingVideo = false;
        });
      }
    }
  }

  double get _uiRotationTurns {
    if (_deviceOrientation == 1) return -0.25;
    if (_deviceOrientation == 2) return 0.5;
    if (_deviceOrientation == 3) return 0.25;
    return 0.0;
  }

  Widget _buildRotated(Widget child) {
    return AnimatedRotation(
      turns: _uiRotationTurns,
      duration: const Duration(milliseconds: 300),
      child: child,
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(backgroundColor: Color(0xFFF4F6F9), body: Center(child: CircularProgressIndicator(color: Colors.blue)));
    }

    double barWidth = MediaQuery.of(context).size.width * 0.85;
    if (barWidth > 380) barWidth = 380;
    const double exposedWidth = 28;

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
                          _buildRotated(const Icon(Icons.inventory_2_outlined, size: 36, color: Colors.black87)),
                          const SizedBox(width: 12),
                          const Text("Chronos", style: TextStyle(fontSize: 26, fontWeight: FontWeight.w400, color: Colors.black87)),
                        ],
                      ),
                      CircleAvatar(
                        radius: 18,
                        backgroundColor: const Color(0xFFEADB29),
                        child: _buildRotated(const Icon(Icons.person, color: Colors.black54, size: 24)),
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
                                // Wrapped in its own RepaintBoundary for video watermark capture
                                Positioned.fill(
                                  child: RepaintBoundary(
                                    key: _overlayBoundaryKey,
                                    child: _buildOverlay(),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 120), // Bottom nav space
              ],
            ),
            
            // Animated Left Yellow Toolbar
            AnimatedPositioned(
              duration: const Duration(milliseconds: 400),
              curve: Curves.easeOutCubic,
              top: 100, // Higher up
              left: _isToolbarOpen ? 0 : -(barWidth - exposedWidth),
              child: GestureDetector(
                onTap: () {
                  setState(() {
                    _isToolbarOpen = !_isToolbarOpen;
                  });
                },
                child: Container(
                  width: barWidth,
                  height: 60,
                  decoration: const BoxDecoration(
                    color: Color(0xFFEADB29),
                    borderRadius: BorderRadius.only(
                      topRight: Radius.circular(12),
                      bottomRight: Radius.circular(12),
                    ),
                    boxShadow: [
                      BoxShadow(color: Colors.black12, blurRadius: 10, offset: Offset(2, 2)),
                    ],
                  ),
                  child: Row(
                    children: [
                      const SizedBox(width: 16),
                      _buildRotated(const Icon(Icons.settings, color: Colors.white, size: 30)),
                      const Spacer(),
                      // Action Buttons
                      IconButton(
                        icon: _buildRotated(_getFlashIcon()),
                        color: Colors.black87,
                        iconSize: 26,
                        onPressed: _toggleFlash,
                      ),
                      const SizedBox(width: 4),
                      IconButton(
                        icon: _buildRotated(const Icon(Icons.edit_square, color: Colors.black87)),
                        iconSize: 26,
                        onPressed: _showEditPICDialog,
                      ),
                      const SizedBox(width: 4),
                      IconButton(
                        icon: _buildRotated(const Icon(Icons.flip_camera_android, color: Colors.black87)),
                        iconSize: 26,
                        onPressed: _switchCamera,
                      ),
                      const SizedBox(width: 4), // Small gap before the exposed tip
                      // Exposed tip space when restricted (ensures buttons aren't visible when closed)
                      SizedBox(width: exposedWidth),
                    ],
                  ),
                ),
              ),
            ),
            
            // REC indicator badge
            if (_isRecordingVideo)
              Positioned(
                top: 80,
                left: 0,
                right: 0,
                child: Center(
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    decoration: BoxDecoration(
                      color: Colors.red.withOpacity(0.85),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _BlinkingDot(),
                        const SizedBox(width: 8),
                        Text(
                          'REC ${_formatRecordingTime(_recordingSeconds)}',
                          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 14, letterSpacing: 1),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            // Full Screen Loading Overlay (Photo)
            if (_isTakingPicture)
              Container(
                color: Colors.black.withOpacity(0.5),
                child: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const CircularProgressIndicator(color: Colors.white),
                      const SizedBox(height: 16),
                      Text(
                        "Sedang Memproses & Menyimpan Foto...",
                        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        "Mengambil frame repainter",
                        style: TextStyle(color: Colors.white.withOpacity(0.7), fontSize: 12),
                      ),
                    ],
                  ),
                ),
              ),
            // Full Screen Processing Overlay (Video Watermark)
            if (_isProcessingVideo)
              Container(
                color: Colors.black.withOpacity(0.7),
                child: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // Animated processing icon
                      SizedBox(
                        width: 80,
                        height: 80,
                        child: Stack(
                          alignment: Alignment.center,
                          children: [
                            CircularProgressIndicator(
                              value: _processingProgress > 0 ? _processingProgress : null,
                              color: const Color(0xFFEADB29),
                              strokeWidth: 4,
                            ),
                            const Icon(Icons.movie_filter, color: Colors.white, size: 32),
                          ],
                        ),
                      ),
                      const SizedBox(height: 20),
                      const Text(
                        "Memproses Media...",
                        style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        "Menambahkan watermark template",
                        style: TextStyle(color: Colors.white.withOpacity(0.7), fontSize: 13),
                      ),
                      if (_processingProgress > 0) ...[
                        const SizedBox(height: 16),
                        SizedBox(
                          width: 200,
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(8),
                            child: LinearProgressIndicator(
                              value: _processingProgress,
                              backgroundColor: Colors.white.withOpacity(0.2),
                              color: const Color(0xFFEADB29),
                              minHeight: 6,
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          '${(_processingProgress * 100).toInt()}%',
                          style: TextStyle(color: Colors.white.withOpacity(0.8), fontSize: 13, fontWeight: FontWeight.w600),
                        ),
                      ],
                    ],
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
                child: SizedBox(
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
                              IconButton(icon: _buildRotated(const Icon(Icons.grid_view_rounded, color: Colors.white, size: 30)), onPressed: _openTemplateGallery),
                              IconButton(
                                icon: _buildRotated(const Icon(Icons.location_on, color: Colors.white, size: 30)), 
                                onPressed: () {
                                  Navigator.push(
                                    context,
                                    MaterialPageRoute(builder: (context) => const ConnectivityTestPage()),
                                  );
                                },
                              ),
                              GestureDetector(
                                onTap: () {
                                  if (_lastMediaPath != null) {
                                    OpenFilex.open(_lastMediaPath!);
                                  } else {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(content: Text('Belum ada foto/video yang diambil pada sesi ini')),
                                    );
                                  }
                                },
                                child: _buildRotated(
                                  Container(
                                    width: 44,
                                    height: 44,
                                    decoration: BoxDecoration(
                                      color: Colors.white24,
                                      shape: BoxShape.circle,
                                      border: Border.all(color: Colors.white, width: 2),
                                      image: _lastMediaPath != null && !_isLastMediaVideo
                                          ? DecorationImage(
                                              image: FileImage(File(_lastMediaPath!)),
                                              fit: BoxFit.cover,
                                            )
                                          : null,
                                    ),
                                    child: _lastMediaPath == null
                                        ? const Icon(Icons.image, color: Colors.white, size: 22)
                                        : _isLastMediaVideo
                                            ? const Icon(Icons.play_arrow_rounded, color: Colors.white, size: 28)
                                            : null,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      // Yellow FAB with hold-to-record progress ring
                      Positioned(
                        right: 24,
                        bottom: 25, // Pop above blue bar
                        child: GestureDetector(
                          onTap: _isTakingPicture ? null : _onTapCapture,
                          onTapDown: _isTakingPicture ? null : _onTapDownCapture,
                          onTapCancel: _isTakingPicture ? null : _onTapCancelCapture,
                          onLongPressStart: _isTakingPicture ? null : _onLongPressStart,
                          onLongPressEnd: _isTakingPicture ? null : _onLongPressEnd,
                          onLongPressCancel: _isTakingPicture ? null : _onLongPressCancel,
                          child: SizedBox(
                            width: 88,
                            height: 88,
                            child: Stack(
                              alignment: Alignment.center,
                              children: [
                                // Circular progress ring (visible during hold)
                                AnimatedBuilder(
                                  animation: _holdAnimController!,
                                  builder: (context, child) {
                                    return CustomPaint(
                                      size: const Size(88, 88),
                                      painter: _HoldProgressPainter(
                                        progress: _holdAnimController!.value,
                                        isRecording: _isRecordingVideo,
                                      ),
                                    );
                                  },
                                ),
                                // Inner button
                                AnimatedContainer(
                                  duration: const Duration(milliseconds: 300),
                                  width: _isRecordingVideo ? 56 : 72,
                                  height: _isRecordingVideo ? 56 : 72,
                                  decoration: BoxDecoration(
                                    color: _isRecordingVideo ? Colors.red : const Color(0xFFEADB29),
                                    borderRadius: _isRecordingVideo 
                                        ? BorderRadius.circular(12) 
                                        : BorderRadius.circular(36),
                                  ),
                                  child: _isTakingPicture
                                      ? const Padding(padding: EdgeInsets.all(12), child: CircularProgressIndicator(color: Colors.white, strokeWidth: 3))
                                      : _isRecordingVideo
                                          ? const Icon(Icons.stop, color: Colors.white, size: 28)
                                          : const SizedBox.shrink(),
                                ),
                              ],
                            ),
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

class _SignaturePainter extends CustomPainter {
  final List<List<Offset>> strokes;
  _SignaturePainter({required this.strokes});

  @override
  void paint(Canvas canvas, Size size) {
    if (strokes.isEmpty) return;
    final paint = Paint()
      ..color = Colors.white
      ..strokeWidth = 2.5
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke;
      
    for (final stroke in strokes) {
      if (stroke.isEmpty) continue;
      final path = Path();
      path.moveTo(stroke.first.dx, stroke.first.dy);
      for (int i = 1; i < stroke.length; i++) {
        path.lineTo(stroke[i].dx, stroke[i].dy);
      }
      canvas.drawPath(path, paint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
}

/// Circular progress ring drawn around the capture FAB while holding
class _HoldProgressPainter extends CustomPainter {
  final double progress; // 0.0 to 1.0
  final bool isRecording;

  _HoldProgressPainter({required this.progress, required this.isRecording});

  @override
  void paint(Canvas canvas, Size size) {
    if (progress <= 0.0 && !isRecording) return;

    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2 - 2;

    // Background ring
    final bgPaint = Paint()
      ..color = Colors.white.withOpacity(0.3)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4;
    canvas.drawCircle(center, radius, bgPaint);

    // Progress arc
    final progressPaint = Paint()
      ..color = isRecording ? Colors.red : Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round;

    final sweepAngle = isRecording ? 2 * pi : (2 * pi * progress);
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      -pi / 2,
      sweepAngle,
      false,
      progressPaint,
    );
  }

  @override
  bool shouldRepaint(covariant _HoldProgressPainter oldDelegate) =>
      oldDelegate.progress != progress || oldDelegate.isRecording != isRecording;
}

/// Blinking red dot for the REC indicator
class _BlinkingDot extends StatefulWidget {
  @override
  State<_BlinkingDot> createState() => _BlinkingDotState();
}

class _BlinkingDotState extends State<_BlinkingDot> with SingleTickerProviderStateMixin {
  late AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 700),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: _controller,
      child: Container(
        width: 10,
        height: 10,
        decoration: const BoxDecoration(
          color: Colors.white,
          shape: BoxShape.circle,
        ),
      ),
    );
  }
}
