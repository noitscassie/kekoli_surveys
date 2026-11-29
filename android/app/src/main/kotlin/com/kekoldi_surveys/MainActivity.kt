package com.kekoldi_surveys

import android.app.Activity
import android.content.Intent
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.IOException

/**
 * Hosts the "save to device" channel used by FileUtil.saveToDevice.
 *
 * Uses the system "create document" picker, so the user chooses where the
 * file goes (Downloads, Drive, an SD card...) and the app needs no storage
 * permissions.
 */
class MainActivity : FlutterActivity() {
    private var pendingResult: MethodChannel.Result? = null
    private var pendingSourcePath: String? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "saveFile" -> startSave(
                        sourcePath = call.argument<String>("path")!!,
                        mimeType = call.argument<String>("mimeType") ?: "text/csv",
                        result = result,
                    )
                    else -> result.notImplemented()
                }
            }
    }

    private fun startSave(sourcePath: String, mimeType: String, result: MethodChannel.Result) {
        if (pendingResult != null) {
            result.error("busy", "A save is already in progress", null)
            return
        }

        pendingResult = result
        pendingSourcePath = sourcePath

        val intent = Intent(Intent.ACTION_CREATE_DOCUMENT).apply {
            addCategory(Intent.CATEGORY_OPENABLE)
            type = mimeType
            putExtra(Intent.EXTRA_TITLE, File(sourcePath).name)
        }
        startActivityForResult(intent, SAVE_FILE_REQUEST_CODE)
    }

    @Deprecated("Deprecated in Java")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode != SAVE_FILE_REQUEST_CODE) return

        val result = pendingResult ?: return
        val sourcePath = pendingSourcePath
        pendingResult = null
        pendingSourcePath = null

        val destination = data?.data
        if (resultCode != Activity.RESULT_OK || destination == null || sourcePath == null) {
            result.success(false) // user cancelled
            return
        }

        try {
            val output = contentResolver.openOutputStream(destination, "wt")
                ?: throw IOException("Couldn't open $destination for writing")
            output.use { out -> File(sourcePath).inputStream().use { it.copyTo(out) } }
            result.success(true)
        } catch (e: Exception) {
            result.error("save_failed", e.message, null)
        }
    }

    companion object {
        private const val CHANNEL = "com.kekoldi_surveys/save_file"
        private const val SAVE_FILE_REQUEST_CODE = 4821
    }
}
