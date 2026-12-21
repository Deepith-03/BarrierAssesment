package com.example.barrier_assessment

import android.app.Activity
import android.content.Intent
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private var reply: MethodChannel.Result? = null
    private var report: String? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "barrier/export").setMethodCallHandler { call, result ->
            if (call.method != "save") {
                result.notImplemented()
            } else if (reply != null) {
                result.error("busy", "Export already active", null)
            } else {
                report = call.argument<String>("content")
                reply = result
                try {
                    startActivityForResult(Intent(Intent.ACTION_CREATE_DOCUMENT).apply {
                        addCategory(Intent.CATEGORY_OPENABLE)
                        type = call.argument<String>("mime") ?: "application/json"
                        putExtra(Intent.EXTRA_TITLE, call.argument<String>("name"))
                    }, 6521)
                } catch (error: Exception) {
                    finishExport(error)
                }
            }
        }
    }

    private fun finishExport(error: Exception?) {
        if (error == null) reply?.success(null) else reply?.error("export", error.message, null)
        reply = null
        report = null
    }

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode != 6521) return
        try {
            if (resultCode == Activity.RESULT_OK) {
                val uri = requireNotNull(data?.data)
                requireNotNull(contentResolver.openOutputStream(uri)).use { it.write(requireNotNull(report).toByteArray()) }
            }
            finishExport(null)
        } catch (error: Exception) {
            finishExport(error)
        }
    }
}

