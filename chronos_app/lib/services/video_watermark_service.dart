import 'dart:io';
import 'package:flutter/foundation.dart' show debugPrint;
import 'package:ffmpeg_kit_flutter_new_https_gpl/ffmpeg_kit.dart';
import 'package:ffmpeg_kit_flutter_new_https_gpl/ffprobe_kit.dart';
import 'package:ffmpeg_kit_flutter_new_https_gpl/return_code.dart';
import 'package:path_provider/path_provider.dart';
import 'package:intl/intl.dart';

/// Service for applying watermark overlays to recorded videos using FFmpeg.
///
/// Uses post-processing approach (same as Timemark-style apps):
/// 1. Raw video is recorded by camera
/// 2. Overlay widget is captured as transparent PNG
/// 3. FFmpeg merges them together using the overlay filter
class VideoWatermarkService {
  /// Apply a watermark overlay PNG onto a raw video file.
  ///
  /// [videoPath] - Path to the raw recorded video (.mp4)
  /// [overlayPngPath] - Path to the transparent PNG overlay image
  ///
  /// Returns the path to the watermarked video, or null if failed.
  static Future<String?> applyWatermark({
    required String videoPath,
    required String overlayPngPath,
  }) async {
    try {
      // 1. Generate unique output path
      final tempDir = await getTemporaryDirectory();
      final timestamp = DateFormat('yyyyMMdd_HHmmss').format(DateTime.now());
      final outputPath = '${tempDir.path}/CHRONOS_VID_$timestamp.mp4';

      // 2. Build FFmpeg command using executeWithArguments for safe path handling
      final filterComplex = '[1:v][0:v]scale2ref=iw:ih[wm][vid];[vid][wm]overlay=0:0';

      final args = <String>[
        '-y',                          // Overwrite output
        '-threads', '0',               // Use all available CPU threads
        '-i', videoPath,               // Input 1: raw video
        '-i', overlayPngPath,          // Input 2: watermark PNG
        '-filter_complex', filterComplex,
        '-c:v', 'libx264',             // Use libx264
        '-preset', 'ultrafast',        // Fastest encoding
        '-tune', 'fastdecode',         // Optimize for fast processing
        '-crf', '30',                  // Reduce filesize/encoding time slightly
        '-pix_fmt', 'yuv420p',         // Best compatibility, avoids extra color conversion overhead
        '-c:a', 'copy',                // Copy audio as-is (no re-encoding)
        '-movflags', '+faststart',     // Optimize for streaming
        outputPath,
      ];

      debugPrint('🎬 FFmpeg args: $args');

      // 4. Execute synchronously (waits for completion)
      final session = await FFmpegKit.executeWithArguments(args);
      final returnCode = await session.getReturnCode();

      if (ReturnCode.isSuccess(returnCode)) {
        // Verify output file exists and has content
        final outputFile = File(outputPath);
        if (await outputFile.exists() && await outputFile.length() > 1000) {
          final size = await outputFile.length();
          debugPrint('✅ Watermarked video: $outputPath (${(size / 1024 / 1024).toStringAsFixed(1)} MB)');

          // Clean up overlay PNG temp file
          try {
            await File(overlayPngPath).delete();
          } catch (_) {}

          return outputPath;
        } else {
          debugPrint('❌ Output file missing or too small');
        }
      } else {
        final logs = await session.getAllLogsAsString();
        debugPrint('❌ FFmpeg failed with code: $returnCode');
        debugPrint('📋 FFmpeg logs:\n$logs');
      }

      return null;
    } catch (e) {
      debugPrint('❌ VideoWatermarkService error: $e');
      return null;
    }
  }
}
