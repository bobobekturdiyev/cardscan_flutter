import 'dart:io';
import 'dart:typed_data';
import 'package:cardscan_flutter/card_result.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:path/path.dart' as path;

class CardScan {
  static const MethodChannel _channel = MethodChannel(
    'uz.programmer.cardscan_flutter',
  );

  static Future<CardResult> show({
    bool enableEnterManually = true,
    String? logoPath,
    String? contentText,
  }) async {
    try {
      // Convert asset path to actual file path if needed
      String? actualLogoPath = logoPath;
      if (logoPath != null && logoPath.startsWith('assets/')) {
        actualLogoPath = await _copyAssetToFile(logoPath);
      }

      final dynamic result = await _channel.invokeMethod('showCardScanner', {
        'enableEnterManually': enableEnterManually,
        'logoPath': actualLogoPath,
        'contentText': contentText,
      });

      if (result == null) {
        throw PlatformException(
          code: 'SCAN_CANCELLED',
          message: 'Card scanning was cancelled or returned no data.',
        );
      }

      // Convert to Map<String, dynamic> for easier handling
      final Map<String, dynamic> resultMap = Map<String, dynamic>.from(
        result as Map,
      );

      return CardResult.fromJson(resultMap);
    } on PlatformException catch (e) {
      throw CardScanException(e.code, e.message);
    } finally {
      // Clean up temporary file if it was created from asset
      if (logoPath != null && logoPath.startsWith('assets/')) {
        // Note: We don't delete immediately as native side might still be using it
        // The temp file will be cleaned up by the system eventually
      }
    }
  }

  /// Copy Flutter asset to a temporary file that native code can access
  static Future<String> _copyAssetToFile(String assetPath) async {
    try {
      // Try loading with the original path first, then without 'assets/' prefix
      ByteData data;
      String assetKey = assetPath;
      
      Exception? firstError;
      try {
        // First try with the path as provided
        data = await rootBundle.load(assetPath);
        assetKey = assetPath;
      } catch (e) {
        firstError = e is Exception ? e : Exception(e.toString());
        // If that fails, try without 'assets/' prefix
        assetKey = assetPath.startsWith('assets/')
            ? assetPath.substring(7)
            : assetPath;
        try {
          data = await rootBundle.load(assetKey);
        } catch (e2) {
          // Both attempts failed
          throw CardScanException(
            'ASSET_LOAD_ERROR',
            'Failed to load asset: "$assetPath" or "$assetKey". '
            'Make sure the asset exists and is declared in pubspec.yaml. '
            'First error: ${firstError.toString()}, Second error: ${e2.toString()}',
          );
        }
      }

      final Uint8List bytes = data.buffer.asUint8List();

      // Get temporary directory
      final Directory tempDir = await getTemporaryDirectory();
      final String fileName = path.basename(assetKey);
      // Use timestamp to ensure unique filename
      final String timestamp = DateTime.now().millisecondsSinceEpoch.toString();
      final String filePath = path.join(tempDir.path, 'cardscan_logo_${timestamp}_$fileName');

      // Write to temporary file
      final File file = File(filePath);
      await file.writeAsBytes(bytes);

      return filePath;
    } catch (e) {
      throw CardScanException(
        'ASSET_LOAD_ERROR',
        'Failed to load asset: $assetPath. Error: $e',
      );
    }
  }
}

class CardScanException implements Exception {
  CardScanException(this.code, this.message);

  final String code;
  final String? message;

  @override
  String toString() => 'CardScanException: [$code] $message';
}
