package uz.programmer.cardscan_flutter

import android.app.Activity
import android.content.Intent
import android.os.Build
import android.os.Parcelable
import com.getbouncer.cardscan.ui.CardScanActivity
import com.getbouncer.cardscan.ui.CardScanSheetResult
import com.getbouncer.scan.framework.Config
import com.getbouncer.cardscan.ui.CardScanSheetResult.Canceled
import com.getbouncer.cardscan.ui.CardScanSheetResult.Completed
import com.getbouncer.cardscan.ui.CardScanSheetResult.Failed
import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.embedding.engine.plugins.activity.ActivityAware
import io.flutter.embedding.engine.plugins.activity.ActivityPluginBinding
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.MethodChannel.MethodCallHandler
import io.flutter.plugin.common.MethodChannel.Result
import io.flutter.plugin.common.PluginRegistry.ActivityResultListener

@Suppress("DEPRECATION")
class CardscanFlutterPlugin : FlutterPlugin,
    MethodCallHandler,
    ActivityAware,
    ActivityResultListener {

    companion object {
        private const val CHANNEL_NAME = "uz.programmer.cardscan_flutter"
        private const val METHOD_SHOW_CARD_SCANNER = "showCardScanner"
        private const val REQUEST_CODE_SCAN = 1001
        private const val INTENT_PARAM_REQUEST = "request"
        private const val INTENT_PARAM_RESULT = "result"
    }

    private lateinit var channel: MethodChannel
    private var activity: Activity? = null
    private var activityBinding: ActivityPluginBinding? = null
    private var pendingResult: Result? = null

    override fun onAttachedToEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        channel = MethodChannel(binding.binaryMessenger, CHANNEL_NAME)
        channel.setMethodCallHandler(this)
    }

    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        channel.setMethodCallHandler(null)
    }

    override fun onMethodCall(call: MethodCall, result: Result) {
        when (call.method) {
            METHOD_SHOW_CARD_SCANNER -> {
                val enableNameExtraction = call.argument<Boolean>("enableNameExtraction") ?: false
                val enableExpiryExtraction = call.argument<Boolean>("enableExpiryExtraction") ?: false
                val enableEnterManually = call.argument<Boolean>("enableEnterManually") ?: true
                launchCardScanner(enableNameExtraction, enableExpiryExtraction, enableEnterManually, result)
            }
            else -> result.notImplemented()
        }
    }

    private fun launchCardScanner(
        enableNameExtraction: Boolean,
        enableExpiryExtraction: Boolean,
        enableEnterManually: Boolean,
        result: Result
    ) {
        val currentActivity = activity
        if (currentActivity == null) {
            result.error("ACTIVITY_UNAVAILABLE", "Flutter activity is not attached.", null)
            return
        }

        if (pendingResult != null) {
            result.error("ALREADY_SCANNING", "A card scan is already in progress.", null)
            return
        }

        // Disable stats upload to prevent unnecessary network requests
        Config.uploadStats = false

        // Create CardScanSheetParams using reflection since it's internal
        // Parameter order: apiKey, enableEnterManually, enableNameExtraction, enableExpiryExtraction
        val params = createCardScanSheetParams(
            enableEnterManually = enableEnterManually,
            enableNameExtraction = enableNameExtraction,
            enableExpiryExtraction = enableExpiryExtraction
        )

        val intent = Intent(currentActivity, CardScanActivity::class.java).apply {
            putExtra(INTENT_PARAM_REQUEST, params)
        }

        pendingResult = result
        try {
            currentActivity.startActivityForResult(intent, REQUEST_CODE_SCAN)
        } catch (error: Exception) {
            pendingResult = null
            result.error("SCANNER_ERROR", "Unable to launch card scanner: ${error.message}", null)
        }
    }

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?): Boolean {
        if (requestCode != REQUEST_CODE_SCAN) {
            return false
        }

        val callback = pendingResult
        pendingResult = null

        if (callback == null) {
            return true
        }

        val scanResult = data.parseResult()

        if (resultCode == Activity.RESULT_OK && scanResult is Completed) {
            val card = scanResult.scannedCard
            val payload = mapOf(
                "pan" to (card.pan ?: ""),
                "cardHolderName" to (card.cardholderName ?: ""),
                "expireDate" to formatExpiry(card.expiryMonth, card.expiryYear)
            )
            callback.success(payload)
            return true
        }

        when (scanResult) {
            is Canceled -> callback.error("USER_CANCELLED", scanResult.reason.toString(), null)
            is Failed -> callback.error("SCAN_FAILED", scanResult.error.localizedMessage ?: "Scan failed.", null)
            null -> callback.error("NO_DATA", "Card scanner returned no data.", null)
            else -> callback.error("UNKNOWN_RESULT", "Card scanner returned an unexpected result.", null)
        }

        return true
    }

    override fun onAttachedToActivity(binding: ActivityPluginBinding) {
        activity = binding.activity
        activityBinding = binding
        binding.addActivityResultListener(this)
    }

    override fun onDetachedFromActivityForConfigChanges() {
        onDetachedFromActivity()
    }

    override fun onReattachedToActivityForConfigChanges(binding: ActivityPluginBinding) {
        onAttachedToActivity(binding)
    }

    override fun onDetachedFromActivity() {
        activityBinding?.removeActivityResultListener(this)
        activityBinding = null
        activity = null
    }

    private fun Intent?.parseResult(): CardScanSheetResult? {
        if (this == null) return null
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            getParcelableExtra(INTENT_PARAM_RESULT, CardScanSheetResult::class.java)
        } else {
            @Suppress("DEPRECATION")
            getParcelableExtra(INTENT_PARAM_RESULT)
        }
    }

    private fun formatExpiry(month: String?, year: String?): String {
        val normalizedMonth = month?.takeIf { it.isNotBlank() }?.padStart(2, '0')
        val normalizedYear = year?.takeIf { it.isNotBlank() }?.takeLast(2)
        return if (normalizedMonth != null && normalizedYear != null) {
            "$normalizedMonth/$normalizedYear"
        } else {
            ""
        }
    }

    /**
     * Create CardScanSheetParams using reflection since it's an internal class.
     * This follows the same pattern as CardScanSheet.present() method.
     */
    private fun createCardScanSheetParams(
        enableEnterManually: Boolean,
        enableNameExtraction: Boolean,
        enableExpiryExtraction: Boolean
    ): Parcelable {
        return try {
            // Use reflection to access the internal CardScanSheetParams class
            val paramsClass = Class.forName("com.getbouncer.cardscan.ui.CardScanSheetParams")
            val constructor = paramsClass.getConstructor(
                Boolean::class.java,
                Boolean::class.java,
                Boolean::class.java
            )
            constructor.newInstance(
                enableEnterManually,
                enableNameExtraction,
                enableExpiryExtraction
            ) as Parcelable
        } catch (e: Exception) {
            throw RuntimeException("Failed to create CardScanSheetParams: ${e.message}", e)
        }
    }
}
