import 'package:cardscan_flutter/card_result.dart';
import 'package:flutter/services.dart';

class CardScan {
  static const MethodChannel _channel = MethodChannel(
    'uz.programmer.cardscan_flutter',
  );

  static Future<CardResult> show({
    bool enableNameExtraction = false,
    bool enableExpiryExtraction = false,
    bool enableEnterManually = true,
  }) async {
    try {
      final dynamic result = await _channel.invokeMethod('showCardScanner', {
        'enableNameExtraction': enableNameExtraction,
        'enableExpiryExtraction': enableExpiryExtraction,
        'enableEnterManually': enableEnterManually,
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
