import 'dart:io';
import 'package:flutter/foundation.dart' show debugPrint;
import 'package:ffmpeg_kit_flutter_new_https_gpl/ffmpeg_kit.dart';
import 'package:ffmpeg_kit_flutter_new_https_gpl/return_code.dart';
import 'package:path_provider/path_provider.dart';
import 'package:intl/intl.dart';

class ImageWatermarkService {
  static Future<String?> applyWatermark({
    required String imagePath,
    required String overlayPngPath,
  }) async {
    try {
      final tempDir = await getTemporaryDirectory();
      final timestamp = DateFormat('yyyyMMdd_HHmmss').format(DateTime.now());
      final outputPath = '${tempDir.path}/CHRONOS_IMG_$timestamp.jpg';

      // FFmpeg command to merge image with overlay
      // Similar to video, we scale the overlay to match the image dimensions
      final filterComplex = '[1:v][0:v]scale2ref=iw:ih[wm][vid];[vid][wm]overlay=0:0';

      final args = <String>[
        '-y',
        '-threads', '0',
        '-i', imagePath,
        '-i', overlayPngPath,
        '-filter_complex', filterComplex,
        '-q:v', '2', // High quality JPEG output
        outputPath,
      ];

      debugPrint('📸 FFmpeg args: $args');

      final session = await FFmpegKit.executeWithArguments(args);
      final returnCode = await session.getReturnCode();

      if (ReturnCode.isSuccess(returnCode)) {
        final outputFile = File(outputPath);
        if (await outputFile.exists() && await outputFile.length() > 0) {
          debugPrint('✅ Watermarked image generated: $outputPath');
          try {
            await File(overlayPngPath).delete();
          } catch (_) {}
          return outputPath;
        }
      } else {
        final logs = await session.getAllLogsAsString();
        debugPrint('❌ FFmpeg failed with code: $returnCode');
        debugPrint('📋 FFmpeg logs:\n$logs');
      }

      return null;
    } catch (e) {
      debugPrint('❌ ImageWatermarkService error: $e');
      return null;
    }
  }
}
