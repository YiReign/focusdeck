package com.focusdeck.app

import android.Manifest
import android.content.pm.PackageManager
import android.os.Build
import android.os.PowerManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun onResume() {
        super.onResume()
        TimerReceiver.foreground = true
    }

    override fun onPause() {
        TimerReceiver.foreground = false
        super.onPause()
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val messenger = flutterEngine.dartExecutor.binaryMessenger
        MethodChannel(messenger, "focusdeck/timer").setMethodCallHandler { call, result ->
            when (call.method) {
                "requestPermission" -> {
                    if (Build.VERSION.SDK_INT >= 33 &&
                        checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) !=
                            PackageManager.PERMISSION_GRANTED
                    ) {
                        requestPermissions(arrayOf(Manifest.permission.POST_NOTIFICATIONS), 710)
                    }
                }
                "schedule" -> TimerReceiver.schedule(this, call.arguments as Map<*, *>)
                "cancel" -> TimerReceiver.cancel(this)
                "elapsed" -> TimerReceiver.elapsed(this, call.arguments as String)
                else -> return@setMethodCallHandler result.notImplemented()
            }
            result.success(null)
        }
        MethodChannel(messenger, "focusdeck/power")
            .setMethodCallHandler { call, result ->
                if (call.method == "saving") {
                    result.success(getSystemService(PowerManager::class.java)?.isPowerSaveMode)
                } else {
                    result.notImplemented()
                }
            }
    }
}
