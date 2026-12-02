package com.tunnaduong.seeli

import android.app.Activity
import android.content.Context
import io.flutter.FlutterInjector
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.embedding.engine.FlutterEngineCache
import io.flutter.embedding.engine.dart.DartExecutor
import io.flutter.plugin.common.MethodChannel

/**
 * Native <-> Flutter bridge for hybrid mode.
 * Existing native screens stay in Kotlin; new features are launched in Flutter via [openFlutterFeature].
 */
object SeeliFlutterBridge {
    const val CHANNEL_NAME = "com.tunnaduong.seeli/bridge"
    const val ENGINE_ID = "seeli_hybrid_engine"

    fun register(flutterEngine: FlutterEngine, activity: Activity) {
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL_NAME)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "closeFeature" -> {
                        activity.runOnUiThread { activity.finish() }
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }
    }

    fun warmUpHybridEngine(context: Context): FlutterEngine {
        val cache = FlutterEngineCache.getInstance()
        cache.get(ENGINE_ID)?.let { return it }

        val loader = FlutterInjector.instance().flutterLoader()
        if (!loader.initialized()) {
            loader.startInitialization(context.applicationContext)
            loader.ensureInitializationComplete(context.applicationContext, null)
        }

        val engine = FlutterEngine(context.applicationContext)
        val entrypoint = DartExecutor.DartEntrypoint(
            loader.findAppBundlePath(),
            "hybridMain"
        )
        engine.dartExecutor.executeDartEntrypoint(entrypoint)
        cache.put(ENGINE_ID, engine)
        return engine
    }

    fun openFlutterFeature(
        context: Context,
        feature: String,
        token: String? = null,
        language: String? = null
    ) {
        val engine = warmUpHybridEngine(context)
        MethodChannel(engine.dartExecutor.binaryMessenger, CHANNEL_NAME).invokeMethod(
            "openFeature",
            mapOf(
                "feature" to feature,
                "token" to token,
                "language" to language
            )
        )
        context.startActivity(
            FlutterActivity.withCachedEngine(ENGINE_ID).build(context)
        )
    }
}
