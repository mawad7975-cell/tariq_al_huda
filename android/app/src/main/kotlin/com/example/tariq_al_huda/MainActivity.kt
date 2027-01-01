package com.example.tariq_al_huda

import android.hardware.GeomagneticField
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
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
