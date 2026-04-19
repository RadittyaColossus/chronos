import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:flutter/foundation.dart' show debugPrint;
import 'package:shared_preferences/shared_preferences.dart';
import 'template_model.dart';

class TemplateApiService {
  // Using ngrok public URL so it works over the internet!
  static const String baseUrl = 'https://rima-nummulitic-chuffily.ngrok-free.dev/api';

  /// Fetch all available templates from the server
  static Future<List<CameraTemplate>> fetchAllTemplates() async {
    final prefs = await SharedPreferences.getInstance();
    try {
      final response = await http.get(
        Uri.parse('$baseUrl/templates'),
        headers: { 'ngrok-skip-browser-warning': 'true' }
      ).timeout(const Duration(seconds: 2)); // Kurangi timeout agar aplikasi tidak freeze lama

      if (response.statusCode == 200) {
        // Simpan cache sukses
        await prefs.setString('cached_all_templates', response.body);
        final List<dynamic> jsonList = json.decode(response.body);
        return jsonList.map((j) => CameraTemplate.fromJson(j)).toList();
      } else {
        debugPrint('Failed to load templates: ${response.statusCode}');
        return _getCachedOrFallbackTemplates(prefs);
      }
    } catch (e) {
      debugPrint('Error fetching templates (Network issue): $e');
      return _getCachedOrFallbackTemplates(prefs);
    }
  }

  /// Get templates from cache, or fallback to default offline
  static List<CameraTemplate> _getCachedOrFallbackTemplates(SharedPreferences prefs) {
    final cached = prefs.getString('cached_all_templates');
    if (cached != null) {
      try {
        final List<dynamic> jsonList = json.decode(cached);
        return jsonList.map((j) => CameraTemplate.fromJson(j)).toList();
      } catch (e) {
        debugPrint('Failed to parse cached all templates: $e');
      }
    }
    return [_getFallbackTemplate(prefs)];
  }


  /// Mutates a JSON template map to only show Logo, Time, PIC, and extra texts (offline mode limit)
  static Map<String, dynamic> _applyOfflineLimitations(Map<String, dynamic> json) {
    json['show_map'] = false;
    json['show_address'] = false;
    json['show_coordinates'] = false;
    json['show_weather'] = false;
    json['show_signature'] = false;
    json['show_video_watermark'] = false;
    
    // Ensure the allowed ones are still visible
    json['show_logo'] = true;
    json['show_timestamp'] = true;
    json['show_pic'] = true;
    
    return json;
  }

  /// Fetch only the active template (the one deployed to devices)
  static Future<CameraTemplate?> fetchActiveTemplate() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final response = await http.get(
        Uri.parse('$baseUrl/templates/active'),
        headers: { 'ngrok-skip-browser-warning': 'true' }
      ).timeout(const Duration(seconds: 3));

      if (response.statusCode == 200) {
        // Cache the successful response
        await prefs.setString('cached_active_template', response.body);
        
        final json = jsonDecode(response.body);
        return CameraTemplate.fromJson(json);
      } else {
        debugPrint('No active template found remotely: ${response.statusCode}');
        return _getFallbackTemplate(prefs);
      }
    } catch (e) {
      debugPrint('Error fetching active template (Offline mode triggered): $e');
      try {
        final prefs = await SharedPreferences.getInstance();
        return _getFallbackTemplate(prefs);
      } catch (e2) {
        return CameraTemplate(id: 'err', name: 'Error', showMap: false, showAddress: false, showCoordinates: false, showWeather: false, showSignature: false);
      }
    }
  }
  
  static CameraTemplate _getFallbackTemplate(SharedPreferences prefs) {
    final cached = prefs.getString('cached_active_template');
    if (cached != null) {
      try {
        final Map<String, dynamic> json = jsonDecode(cached);
        final limitedJson = _applyOfflineLimitations(json);
        return CameraTemplate.fromJson(limitedJson);
      } catch (e) {
        debugPrint('Failed to parse cached template: $e');
      }
    }
    
    // Hardcoded fallback if there's no cache at all
    final fallbackJson = {
      'id': 'offline_fallback',
      'name': 'Offline Default',
      'is_active': true,
      'box_color': '#1C1C1E',
      'accent_color': '#3B82F6',
      'text_color': '#FFFFFF',
      'pic_color': '#FFD700',
      'box_opacity': 0.95,
      'show_logo': true,
      'show_timestamp': true,
      'show_pic': true,
      'show_map': false,
      'show_address': false,
      'show_coordinates': false,
      'show_weather': false,
      'show_signature': false,
      'show_video_watermark': false,
      'header_pos': {'x': 16, 'y': 570, 'rotation': 0},
      'body_pos': {'x': 16, 'y': 620, 'rotation': 0},
      'custom_texts': []
    };
    
    return CameraTemplate.fromJson(fallbackJson);
  }
}
