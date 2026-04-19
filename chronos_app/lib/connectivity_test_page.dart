import 'dart:async';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:flutter_internet_speed_test/flutter_internet_speed_test.dart';
import 'models/diagnostic_model.dart';
import 'services/diagnostic_service.dart';
import 'dart:io';

class ConnectivityTestPage extends StatefulWidget {
  const ConnectivityTestPage({super.key});

  @override
  State<ConnectivityTestPage> createState() => _ConnectivityTestPageState();
}

class _ConnectivityTestPageState extends State<ConnectivityTestPage> with TickerProviderStateMixin {
  final internetSpeedTest = FlutterInternetSpeedTest();
  
  // GPS State
  Position? _currentPosition;
  double _accuracy = 0;
  bool _isGpsLocked = false;
  
  // Speedtest State
  double _downloadSpeed = 0;
  double _uploadSpeed = 0;
  int _ping = 0;
  double _testProgress = 0;
  bool _isTesting = false;
  String _testStatus = "Idle";
  
  // Backend State
  bool _isSyncing = false;
  DateTime? _lastSyncTime;

  late AnimationController _pulseController;
  late Animation<double> _pulseAnimation;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    )..repeat(reverse: true);
    _pulseAnimation = Tween<double>(begin: 1.0, end: 1.2).animate(
      CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut),
    );

    _initGpsTracking();
  }

  @override
  void dispose() {
    _pulseController.dispose();
    super.dispose();
  }

  void _initGpsTracking() async {
    bool serviceEnabled;
    LocationPermission permission;

    serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) return;

    permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) return;
    }

    Geolocator.getPositionStream(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.best,
        distanceFilter: 0,
      ),
    ).listen((Position position) {
      if (mounted) {
        setState(() {
          _currentPosition = position;
          _accuracy = position.accuracy;
          _isGpsLocked = _accuracy < 20; // Consider locked if < 20m
        });
      }
    });
  }

  Future<void> _runSpeedTest() async {
    if (_isTesting) return;

    setState(() {
      _isTesting = true;
      _testProgress = 0;
      _downloadSpeed = 0;
      _uploadSpeed = 0;
      _ping = 0;
      _testStatus = "Measuring Ping Latency...";
    });

    // Simple TCP Ping to Cloudflare Edge
    int totalPing = 0;
    int successCount = 0;
    for (int i = 0; i < 3; i++) {
      final stopwatch = Stopwatch()..start();
      try {
        final socket = await Socket.connect('1.1.1.1', 443, timeout: const Duration(seconds: 2));
        stopwatch.stop();
        socket.destroy();
        totalPing += stopwatch.elapsedMilliseconds;
        successCount++;
        await Future.delayed(const Duration(milliseconds: 100)); // small delay between pings
      } catch (_) {}
    }

    if (!mounted) return;
    setState(() {
      _ping = successCount > 0 ? (totalPing ~/ successCount) : -1;
      _testStatus = "Initializing Fast.com...";
    });

    internetSpeedTest.startTesting(
      onStarted: () {
        setState(() => _testStatus = "Selecting optimal server...");
      },
      onCompleted: (TestResult download, TestResult upload) {
        setState(() {
          _downloadSpeed = download.transferRate;
          _uploadSpeed = upload.transferRate;
          _testProgress = 1.0;
          _isTesting = false;
          _testStatus = "Completed";
        });
        _syncToBackend();
      },
      onProgress: (double percent, TestResult data) {
        setState(() {
          _testProgress = percent / 100;
          if (data.type == TestType.download) {
            _downloadSpeed = data.transferRate;
            _testStatus = "Testing Download...";
          } else {
            _uploadSpeed = data.transferRate;
            _testStatus = "Testing Upload...";
          }
        });
      },
      onError: (String errorMessage, String speedTestError) {
        setState(() {
          _isTesting = false;
          _testStatus = "Error: $errorMessage";
        });
      },
      onDefaultServerSelectionInProgress: () {
        setState(() => _testStatus = "Searching for Netflix CDN...");
      },
      onDefaultServerSelectionDone: (Client? client) {
        setState(() => _testStatus = "Connected to ${client?.isp ?? 'Optimal Server'}");
      },
      onDownloadComplete: (TestResult data) {
         setState(() => _downloadSpeed = data.transferRate);
      },
      onUploadComplete: (TestResult data) {
         setState(() => _uploadSpeed = data.transferRate);
      },
    );
  }

  Future<void> _syncToBackend() async {
    if (_currentPosition == null) return;
    
    setState(() => _isSyncing = true);
    
    final report = DiagnosticReport(
      latitude: _currentPosition!.latitude,
      longitude: _currentPosition!.longitude,
      accuracy: _accuracy,
      download: _downloadSpeed,
      upload: _uploadSpeed,
      ping: _ping,
      provider: "Auto-detected",
      device: Platform.isAndroid ? "Android Device" : "iOS Device",
    );

    final success = await DiagnosticService.sendReport(report);
    
    if (mounted) {
      setState(() {
        _isSyncing = false;
        if (success) {
          _lastSyncTime = DateTime.now();
        }
      });
      
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(success ? "✅ Results saved to cloud" : "❌ Sync failed"),
          backgroundColor: success ? Colors.green[800] : Colors.red[800],
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0F172A), // Dark slate blue
      body: CustomScrollView(
        slivers: [
          SliverAppBar(
            backgroundColor: Colors.transparent,
            elevation: 0,
            leading: IconButton(
              icon: const Icon(Icons.arrow_back_ios_new, color: Colors.white),
              onPressed: () => Navigator.pop(context),
            ),
            title: const Text("Network Diagnostics", 
              style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 20)),
            centerTitle: true,
            pinned: true,
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.all(24.0),
              child: Column(
                children: [
                  _buildGpsCard(),
                  const SizedBox(height: 24),
                  _buildSpeedCard(),
                  const SizedBox(height: 24),
                  _buildStatusCard(),
                  const SizedBox(height: 40),
                  _buildActionButton(),
                  const SizedBox(height: 20),
                ],
              ),
            ),
          )
        ],
      ),
    );
  }

  Widget _buildGpsCard() {
    Color statusColor = Colors.red;
    String statusText = "Searching...";
    if (_isGpsLocked) {
      statusColor = Colors.greenAccent;
      statusText = "Locked & Accurate";
    } else if (_currentPosition != null) {
      statusColor = Colors.orange;
      statusText = "Weak Signal";
    }

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.05),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: Colors.white.withOpacity(0.1)),
      ),
      child: Column(
        children: [
          Row(
            children: [
              ScaleTransition(
                scale: _pulseAnimation,
                child: Container(
                  width: 12, height: 12,
                  decoration: BoxDecoration(color: statusColor, shape: BoxShape.circle,
                    boxShadow: [BoxShadow(color: statusColor.withOpacity(0.5), blurRadius: 10, spreadRadius: 2)]),
                ),
              ),
              const SizedBox(width: 12),
              Text(statusText, style: TextStyle(color: statusColor, fontWeight: FontWeight.bold)),
              const Spacer(),
              const Icon(Icons.gps_fixed, color: Colors.white54, size: 20),
            ],
          ),
          const SizedBox(height: 20),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              _buildMetric("ACCURACY", "${_accuracy.toStringAsFixed(1)}m"),
              Container(width: 1, height: 30, color: Colors.white10),
              _buildMetric("ALTITUDE", "${_currentPosition?.altitude.toInt() ?? 0}m"),
            ],
          ),
          const SizedBox(height: 20),
          Text("${_currentPosition?.latitude ?? 0.0}, ${_currentPosition?.longitude ?? 0.0}",
            style: const TextStyle(color: Colors.white38, fontSize: 12, fontFamily: 'monospace')),
        ],
      ),
    );
  }

  Widget _buildSpeedCard() {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Colors.white.withOpacity(0.08), Colors.white.withOpacity(0.02)],
        ),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: Colors.white.withOpacity(0.1)),
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text("Data Speed", style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold)),
              if (_isTesting)
                SizedBox(width: 20, height: 20, child: CircularProgressIndicator(value: _testProgress, strokeWidth: 2, color: Colors.blueAccent)),
            ],
          ),
          const SizedBox(height: 30),
          Row(
            children: [
              Expanded(child: _buildSpeedGauge("DOWNLOAD", _downloadSpeed, Colors.blueAccent, isLoading: _isTesting && _testProgress <= 0.5)),
              const SizedBox(width: 20),
              Expanded(child: _buildSpeedGauge("UPLOAD", _uploadSpeed, Colors.purpleAccent, isLoading: _isTesting && _testProgress > 0.5)),
            ],
          ),
          const SizedBox(height: 30),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.timer_outlined, color: Colors.white54, size: 16),
              const SizedBox(width: 8),
              Text(
                _ping == -1 ? "PING: Timeout" : "PING: ${_ping}ms", 
                style: const TextStyle(color: Colors.white54, fontWeight: FontWeight.bold)
              ),
            ],
          )
        ],
      ),
    );
  }

  Widget _buildSpeedGauge(String label, double speed, Color color, {bool isLoading = false}) {
    return Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (isLoading)
              const Padding(
                padding: EdgeInsets.only(right: 6.0),
                child: SizedBox(width: 10, height: 10, child: CircularProgressIndicator(strokeWidth: 1.5, color: Colors.blueAccent)),
              ),
            Text(label, style: const TextStyle(color: Colors.white54, fontSize: 10, letterSpacing: 1.2)),
          ],
        ),
        const SizedBox(height: 8),
        Text(speed.toStringAsFixed(1), style: TextStyle(color: color, fontSize: 32, fontWeight: FontWeight.w900)),
        const Text("Mbps", style: TextStyle(color: Colors.white38, fontSize: 12)),
      ],
    );
  }

  Widget _buildMetric(String label, String value) {
    return Column(
      children: [
        Text(label, style: const TextStyle(color: Colors.white54, fontSize: 10, letterSpacing: 1)),
        const SizedBox(height: 4),
        Text(value, style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold)),
      ],
    );
  }

  Widget _buildStatusCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.black26,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          Icon(Icons.cloud_done, color: _lastSyncTime != null ? Colors.greenAccent : Colors.white24),
          const SizedBox(width: 12),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text("Cloud Database Sync", style: TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold)),
              Text(_lastSyncTime != null 
                ? "Last sync: ${_lastSyncTime!.hour}:${_lastSyncTime!.minute.toString().padLeft(2, '0')}" 
                : "Not synced today", 
                style: const TextStyle(color: Colors.white38, fontSize: 11)),
            ],
          ),
          const Spacer(),
          if (_isSyncing)
            const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white54)),
        ],
      ),
    );
  }

  Widget _buildActionButton() {
    return Container(
      width: double.infinity,
      height: 64,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(32),
        gradient: LinearGradient(
          colors: _isTesting 
            ? [Colors.blueGrey, Colors.grey] 
            : [const Color(0xFF3B82F6), const Color(0xFF2563EB)],
        ),
        boxShadow: [
          if (!_isTesting)
            BoxShadow(color: Colors.blueAccent.withOpacity(0.3), blurRadius: 20, offset: const Offset(0, 8))
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: _isTesting ? null : _runSpeedTest,
          borderRadius: BorderRadius.circular(32),
          child: Center(
            child: _isTesting
              ? const Text("TESTING IN PROGRESS...", style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, letterSpacing: 1.2))
              : const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.bolt, color: Colors.white),
                    SizedBox(width: 8),
                    Text("START FULL SCAN", style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16, letterSpacing: 1)),
                  ],
                ),
          ),
        ),
      ),
    );
  }
}
