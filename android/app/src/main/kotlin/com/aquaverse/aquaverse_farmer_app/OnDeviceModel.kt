package com.aquaverse.aquaverse_farmer_app

import com.google.mlkit.genai.common.DownloadStatus
import com.google.mlkit.genai.common.FeatureStatus
import com.google.mlkit.genai.prompt.Generation
import com.google.mlkit.genai.prompt.TextPart
import com.google.mlkit.genai.prompt.generateContentRequest
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.MainScope
import kotlinx.coroutines.cancel
import kotlinx.coroutines.launch

/**
 * Gemini Nano through ML Kit GenAI. Only some phones have it, so every failure
 * to ask about it is reported as "unavailable" and Dart carries on without it.
 */
class OnDeviceModel(messenger: BinaryMessenger) : MethodChannel.MethodCallHandler {
    private val scope = MainScope()
    private val channel = MethodChannel(messenger, "aquaverse/on_device_model")
    private val client by lazy { Generation.getClient() }

    init {
        channel.setMethodCallHandler(this)
    }

    fun close() {
        channel.setMethodCallHandler(null)
        scope.cancel()
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        val work: suspend () -> Any? =
            when (call.method) {
                "status" -> ::status
                "download" -> ::download
                "generate" -> { { generate(call.argument<String>("prompt")!!) } }
                else -> return result.notImplemented()
            }
        scope.launch {
            try {
                result.success(work())
            } catch (e: CancellationException) {
                throw e
            } catch (e: Exception) {
                result.error("on_device_model", e.message, null)
            }
        }
    }

    private suspend fun status(): String =
        when (client.checkStatus()) {
            FeatureStatus.AVAILABLE -> "available"
            FeatureStatus.DOWNLOADABLE -> "downloadable"
            FeatureStatus.DOWNLOADING -> "downloading"
            else -> "unavailable"
        }

    private suspend fun download(): Any? {
        client.download().collect { if (it is DownloadStatus.DownloadFailed) throw it.e }
        return null
    }

    private suspend fun generate(prompt: String): String? =
        client
            .generateContent(
                generateContentRequest(TextPart(prompt)) {
                    temperature = 0.2f
                    topK = 10
                    maxOutputTokens = 256
                },
            ).candidates
            .firstOrNull()
            ?.text
}
