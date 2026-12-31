package yana.nostr

import android.os.Build
import android.os.Bundle
import android.view.Display
import io.flutter.embedding.android.FlutterFragmentActivity

class MainActivity: FlutterFragmentActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        requestHighestRefreshRate()
    }

    /**
     * Asks for the display's highest refresh rate.
     *
     * Displays with adaptive refresh (Pixel, Android 15+) otherwise render an
     * app that does not vote at 60 Hz, raising it only while a finger touches
     * the screen: a fling then drops from 120 to 60 Hz mid-motion, seen as
     * judder. The vote only counts while the app draws, so an idle screen still
     * drops to a low rate.
     */
    private fun requestHighestRefreshRate() {
        val display: Display = (if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            display
        } else {
            @Suppress("DEPRECATION")
            windowManager.defaultDisplay
        }) ?: return
        val current = display.mode
        val best = display.supportedModes
            .filter {
                it.physicalWidth == current.physicalWidth &&
                    it.physicalHeight == current.physicalHeight
            }
            .maxByOrNull { it.refreshRate } ?: return
        val params = window.attributes
        params.preferredDisplayModeId = best.modeId
        params.preferredRefreshRate = best.refreshRate
        window.attributes = params
    }
//class MainActivity : FlutterFragmentActivity() {
//    private val CHANNEL = "flutter.native/helper"
//
//    private val secp256k1 = Secp256k1.get()
//
//    @ExperimentalStdlibApi
//    override fun configureFlutterEngine(@NonNull flutterEngine: FlutterEngine) {
//        super.configureFlutterEngine(flutterEngine);
//        MethodChannel(
//            flutterEngine.dartExecutor.binaryMessenger,
//            CHANNEL
//        ).setMethodCallHandler { call, result ->
//            when {
//                call.method.equals("verifySignature") -> {
//                    verifySignature(call, result)
//                }
//            }
//        }
//    }
//    fun verifySignature(
//        call: MethodCall, result: MethodChannel.Result
//    ) {
//        var sig = call.argument<ByteArray>("signature");
//        var hash = call.argument<ByteArray>("hash");
//        var pubKey = call.argument<ByteArray>("pubKey");
//
//        result.success(secp256k1.verifySchnorr(sig!!, hash!!, pubKey!!));
//    }
//
//    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
//        super.onActivityResult(requestCode, resultCode, data)
//        if (requestCode == REQUEST_CODE) {
//            if (resultCode == Activity.RESULT_OK) {
//                // Handle the result from the other app here
//                val resultData = data?.getStringExtra("signature")
//                // Send the result back to Flutter
//                myResult.success(resultData)
//            } else {
//                myResult.success(null)
//            }
//        }
//    }
}
