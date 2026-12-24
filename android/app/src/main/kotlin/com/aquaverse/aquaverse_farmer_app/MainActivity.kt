package com.aquaverse.aquaverse_farmer_app

import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine

class MainActivity : FlutterActivity() {
    private var model: OnDeviceModel? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        model = OnDeviceModel(flutterEngine.dartExecutor.binaryMessenger)
        registerBatteryLimits(this, flutterEngine.dartExecutor.binaryMessenger)
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        model?.close()
        model = null
        super.cleanUpFlutterEngine(flutterEngine)
    }
}
