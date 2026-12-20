package edu.woxsen.knock

import android.content.ActivityNotFoundException
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.os.PowerManager
import android.provider.Settings
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    companion object {
        private const val BATTERY_CHANNEL = "edu.woxsen.knock/battery"
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, BATTERY_CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "isIgnoringBatteryOptimizations" -> {
                        result.success(isIgnoringBatteryOptimizations())
                    }
                    "openBatterySettings" -> {
                        result.success(openBatterySettings())
                    }
                    else -> result.notImplemented()
                }
            }
    }

    private fun isIgnoringBatteryOptimizations(): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.M) return true
        val pm = getSystemService(Context.POWER_SERVICE) as? PowerManager ?: return false
        return pm.isIgnoringBatteryOptimizations(packageName)
    }

    /**
     * Opens the actual Android settings screen (NEVER the one-tap exemption pop-up).
     * Returns the action name that opened, or null if none succeeded.
     */
    private fun openBatterySettings(): String? {
        val pkgUri = Uri.parse("package:$packageName")

        // (a) Best-effort direct app battery settings screen (present on some builds).
        val appBatteryIntent = Intent("android.settings.APP_BATTERY_SETTINGS").apply {
            data = pkgUri
            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        }
        if (tryStartActivity(appBatteryIntent)) {
            return "android.settings.APP_BATTERY_SETTINGS"
        }

        // (b) App Info screen, where Battery > Unrestricted lives on Samsung/Pixel/etc.
        val appDetailsIntent = Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS).apply {
            data = pkgUri
            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        }
        if (tryStartActivity(appDetailsIntent)) {
            return Settings.ACTION_APPLICATION_DETAILS_SETTINGS
        }

        // (c) System battery optimization list fallback.
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            val listIntent = Intent(Settings.ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS).apply {
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            }
            if (tryStartActivity(listIntent)) {
                return Settings.ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS
            }
        }

        return null
    }

    private fun tryStartActivity(intent: Intent): Boolean {
        if (intent.resolveActivity(packageManager) == null) return false
        return try {
            startActivity(intent)
            true
        } catch (_: ActivityNotFoundException) {
            false
        } catch (_: SecurityException) {
            false
        } catch (_: Throwable) {
            false
        }
    }
}
