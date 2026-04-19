import 'dart:convert';
import 'package:flutter/material.dart';

class CameraTemplate {
  final String id;
  final String name;
  final bool isActive;
  final String thumbnailUrl;
  
  // Style configurations
  final String boxColor;      // Hex: #1C1C1E
  final String boxGradient;   // Optional gradient
  final String accentColor;   // Hex: #3B82F6
  final String textColor;     // Hex: #FFFFFF
  final String picColor;      // Hex: #FFD700
  final double boxOpacity;    // 0.0 to 1.0

  // Visibility toggles
  final bool showMap;
  final bool showLogo;
  final bool showTimestamp;
  final bool showAddress;
  final bool showCoordinates;
  final bool showPIC;
  final bool showWeather;
  final bool showSignature;
  final bool showVideoWatermark;

  // Layout positions from the visual editor
  final Map<String, dynamic> headerPos;
  final Map<String, dynamic> bodyPos;
  final List<Map<String, dynamic>> dynamicFields;
  final List<Map<String, dynamic>> customTexts;

  // Custom logo (base64 data URL or path)
  final String logoUrl;

  CameraTemplate({
    required this.id,
    required this.name,
    this.isActive = false,
    this.thumbnailUrl = '',
    this.boxColor = '#1C1C1E',
    this.accentColor = '#3B82F6',
    this.textColor = '#FFFFFF',
    this.picColor = '#FFD700',
    this.boxOpacity = 0.95,
    this.showMap = true,
    this.showLogo = true,
    this.showTimestamp = true,
    this.showAddress = true,
    this.showCoordinates = true,
    this.showPIC = true,
    this.showWeather = false,
    this.showSignature = false,
    this.showVideoWatermark = false,
    this.boxGradient = '',
    this.dynamicFields = const [],
    this.headerPos = const {'x': 16, 'y': 570, 'rotation': 0},
    this.bodyPos = const {'x': 16, 'y': 620, 'rotation': 0},
    this.customTexts = const [],
    this.logoUrl = '',
  });

  // Convert JSON from Golang API to Object
  factory CameraTemplate.fromJson(Map<String, dynamic> json) {
    // Parse JSON-stringified fields from the API
    Map<String, dynamic> parseJsonField(dynamic value, Map<String, dynamic> fallback) {
      if (value == null) return fallback;
      if (value is Map<String, dynamic>) return value;
      if (value is String && value.isNotEmpty) {
        try { return Map<String, dynamic>.from(jsonDecode(value)); } catch (_) {}
      }
      return fallback;
    }

    List<Map<String, dynamic>> parseCustomTexts(dynamic value) {
      if (value == null) return [];
      if (value is List) return value.map((e) => Map<String, dynamic>.from(e)).toList();
      if (value is String && value.isNotEmpty) {
        try {
          final list = jsonDecode(value) as List;
          return list.map((e) => Map<String, dynamic>.from(e)).toList();
        } catch (_) {}
      }
      return [];
    }

    return CameraTemplate(
      id: json['id'] ?? '',
      name: json['name'] ?? 'Custom Template',
      isActive: json['is_active'] ?? false,
      thumbnailUrl: json['thumbnail_url'] ?? '',
      boxColor: json['box_color'] ?? '#1C1C1E',
      accentColor: json['accent_color'] ?? '#3B82F6',
      textColor: json['text_color'] ?? '#FFFFFF',
      picColor: json['pic_color'] ?? '#FFD700',
      boxOpacity: (json['box_opacity'] ?? 0.95).toDouble(),
      showMap: json['show_map'] ?? true,
      showLogo: json['show_logo'] ?? true,
      showTimestamp: json['show_timestamp'] ?? true,
      showAddress: json['show_address'] ?? true,
      showCoordinates: json['show_coordinates'] ?? true,
      showPIC: json['show_pic'] ?? true,
      showWeather: json['show_weather'] ?? false,
      showSignature: json['show_signature'] ?? false,
      showVideoWatermark: json['show_video_watermark'] ?? false,
      boxGradient: json['box_gradient'] ?? '',
      headerPos: parseJsonField(json['header_pos'], {'x': 16, 'y': 570, 'rotation': 0}),
      bodyPos: parseJsonField(json['body_pos'], {'x': 16, 'y': 620, 'rotation': 0}),
      dynamicFields: parseCustomTexts(json['dynamic_fields']),
      customTexts: parseCustomTexts(json['custom_texts']),
      logoUrl: json['logo_url'] ?? '',
    );
  }

  // To help Flutter convert Hex String to Color object
  Color getBoxColor() => _colorFromHex(boxColor).withOpacity(boxOpacity);
  Color getAccentColor() => _colorFromHex(accentColor);
  Color getTextColor() => _colorFromHex(textColor);
  Color getPicColor() => _colorFromHex(picColor);

  static Color _colorFromHex(String hexColor) {
    hexColor = hexColor.toUpperCase().replaceAll('#', '');
    if (hexColor.length == 6) hexColor = 'FF$hexColor';
    return Color(int.parse(hexColor, radix: 16));
  }
}
