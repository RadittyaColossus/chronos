import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:flutter/foundation.dart';
import '../models/diagnostic_model.dart';
import '../models/template_api_service.dart';

class DiagnosticService {
  static const String baseUrl = TemplateApiService.baseUrl;

  static Future<bool> sendReport(DiagnosticReport report) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/diagnostics'),
        headers: {
          'Content-Type': 'application/json',
          'ngrok-skip-browser-warning': 'true'
        },
        body: jsonEncode(report.toJson()),
      ).timeout(const Duration(seconds: 5));

      if (response.statusCode == 201 || response.statusCode == 200) {
        debugPrint('✅ Diagnostic report sent successfully');
        return true;
      } else {
        debugPrint('❌ Failed to send diagnostic: ${response.statusCode}');
        return false;
      }
    } catch (e) {
      debugPrint('❌ Error sending diagnostic: $e');
      return false;
    }
  }
}
