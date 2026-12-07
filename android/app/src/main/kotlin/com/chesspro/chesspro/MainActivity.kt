package com.chesspro.chesspro

import android.content.Intent
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "updates")
            .setMethodCallHandler { call, result ->
                val folder = File(cacheDir, "updates")
                when (call.method) {
                    "folder" -> {
                        folder.mkdirs()
                        result.success(folder.path)
                    }
                    // Hands a downloaded APK to Android's installer, which
                    // asks the user and checks the signature.
                    "install" -> try {
                        val file = File(folder, call.arguments as String)
                        val uri = FileProvider.getUriForFile(
                            this, "$packageName.updates", file,
                        )
                        startActivity(
                            Intent(Intent.ACTION_VIEW)
                                .setDataAndType(
                                    uri,
                                    "application/vnd.android.package-archive",
                                )
                                .addFlags(
                                    Intent.FLAG_GRANT_READ_URI_PERMISSION or
                                        Intent.FLAG_ACTIVITY_NEW_TASK,
                                ),
                        )
                        result.success(null)
                    } catch (e: Exception) {
                        result.error("install", e.message, null)
                    }
                    else -> result.notImplemented()
                }
            }
    }
}
