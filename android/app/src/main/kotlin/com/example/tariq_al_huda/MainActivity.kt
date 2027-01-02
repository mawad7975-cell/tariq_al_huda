package com.example.tariq_al_huda

import android.content.Intent
import android.hardware.GeomagneticField
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "tariq/share")
            .setMethodCallHandler { call, result ->
                if (call.method == "text") {
                    val send = Intent(Intent.ACTION_SEND)
                        .setType("text/plain")
                        .putExtra(Intent.EXTRA_TEXT, call.arguments as String)
                    startActivity(Intent.createChooser(send, null))
                    result.success(null)
                } else {
                    result.notImplemented()
                }
            }
        // Difference between magnetic and true north at the given place.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "tariq/compass")
            .setMethodCallHandler { call, result ->
                if (call.method == "declination") {
                    val field = GeomagneticField(
                        call.argument<Double>("lat")!!.toFloat(),
                        call.argument<Double>("lng")!!.toFloat(),
                        0f,
                        System.currentTimeMillis(),
                    )
                    result.success(field.declination.toDouble())
                } else {
                    result.notImplemented()
                }
            }
    }
}
