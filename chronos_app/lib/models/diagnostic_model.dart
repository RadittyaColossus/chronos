class DiagnosticReport {
  final double latitude;
  final double longitude;
  final double accuracy;
  final double download;
  final double upload;
  final int ping;
  final String provider;
  final String device;

  DiagnosticReport({
    required this.latitude,
    required this.longitude,
    required this.accuracy,
    required this.download,
    required this.upload,
    required this.ping,
    required this.provider,
    required this.device,
  });

  Map<String, dynamic> toJson() {
    return {
      'latitude': latitude,
      'longitude': longitude,
      'accuracy': accuracy,
      'download': download,
      'upload': upload,
      'ping': ping,
      'provider': provider,
      'device': device,
    };
  }
}
