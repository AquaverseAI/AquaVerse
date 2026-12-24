package com.aquaverse.aquaverse_farmer_app

import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.PowerManager
import android.provider.Settings
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel

/** Whether the battery saver may delay the background check, and where to change it. */
fun registerBatteryLimits(
    context: Context,
    messenger: BinaryMessenger,
) {
    MethodChannel(messenger, "aquaverse/battery").setMethodCallHandler { call, result ->
        when (call.method) {
            "limited" -> {
                val power = context.getSystemService(PowerManager::class.java)
                result.success(!power.isIgnoringBatteryOptimizations(context.packageName))
            }
            "open" -> {
                context.startActivity(
                    Intent(
                        Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
                        Uri.fromParts("package", context.packageName, null),
                    ),
                )
                result.success(null)
            }
            else -> result.notImplemented()
        }
    }
}
