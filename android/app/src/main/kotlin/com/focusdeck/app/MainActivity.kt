package com.focusdeck.app

import android.os.PowerManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "focusdeck/power")
            .setMethodCallHandler { call, result ->
                if (call.method == "saving") {
                    result.success(getSystemService(PowerManager::class.java)?.isPowerSaveMode)
                } else {
                    result.notImplemented()
                }
            }
    }
}
