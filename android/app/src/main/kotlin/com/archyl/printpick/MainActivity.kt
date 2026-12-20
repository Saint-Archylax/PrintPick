package com.archyl.printpick

import android.content.ActivityNotFoundException
import androidx.core.content.FileProvider
import java.net.URL
import javax.net.ssl.HttpsURLConnection
import android.content.Intent
import android.net.Uri
import android.graphics.pdf.PdfRenderer
import android.os.ParcelFileDescriptor
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "com.archyl.printpick/files")
            .setMethodCallHandler { call, result ->
                val url = call.argument<String>("url")
                val format = call.argument<String>("format")?.lowercase()
                if (call.method != "open" || url == null) {
                    result.notImplemented()
                } else if (!url.matches(Regex("https://res[.]cloudinary[.]com/axoafxtn/(image|raw)/upload/[a-zA-Z0-9_./-]+")) ||
                    url.contains("..")) {
                    result.error("invalid-link", "Invalid file link", null)
                } else if (url.contains("/raw/upload/")) {
                    val mime = when (format) {
                        "pdf" -> "application/pdf"
                        "doc" -> "application/msword"
                        "docx" -> "application/vnd.openxmlformats-officedocument.wordprocessingml.document"
                        else -> null
                    }
                    if (mime == null) result.error("invalid-format", "Unsupported document", null)
                    else openDocument(url, ".$format", mime, result)
                } else {
                    try {
                        startActivity(Intent(Intent.ACTION_VIEW, Uri.parse(url)))
                        result.success(null)
                    } catch (_: Exception) {
                        result.error("open-failed", "Cannot open file", null)
                    }
                }
            }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "com.archyl.printpick/pdf")
            .setMethodCallHandler { call, result ->
                val path = call.arguments as? String
                if (call.method != "pageCount" || path == null) {
                    result.notImplemented()
                } else {
                    //count pages off the ui thread
                    Thread {
                        val count = try {
                            ParcelFileDescriptor.open(File(path), ParcelFileDescriptor.MODE_READ_ONLY).use {
                                PdfRenderer(it).use { pdf -> pdf.pageCount }
                            }
                        } catch (_: Exception) {
                            null
                        }
                        runOnUiThread { result.success(count) }
                    }.start()
                }
            }
    }

    private fun openDocument(url: String, suffix: String, mime: String, result: MethodChannel.Result) {
        Thread {
            var temp: File? = null
            try {
                val folder = File(cacheDir, "order_view")
                folder.mkdirs()
                //clear older previews
                folder.listFiles()?.forEach {
                    if (System.currentTimeMillis() - it.lastModified() > 86400000L) it.delete()
                }
                val connection = URL(url).openConnection() as HttpsURLConnection
                val file = File.createTempFile("order_", suffix, folder)
                temp = file
                try {
                    connection.instanceFollowRedirects = false
                    val status = connection.responseCode
                    if (status == 401 || status == 403) {
                        file.delete()
                        runOnUiThread { result.error("delivery-denied", "Access denied", null) }
                        return@Thread
                    }
                    check(status == 200)
                    connection.inputStream.use { input ->
                        file.outputStream().use { output ->
                            val buffer = ByteArray(8192)
                            var total = 0
                            while (true) {
                                val size = input.read(buffer)
                                if (size < 0) break
                                total += size
                                check(total <= 10 * 1024 * 1024)
                                output.write(buffer, 0, size)
                            }
                            check(total > 0)
                        }
                    }
                } finally {
                    connection.disconnect()
                }
                runOnUiThread {
                    try {
                        check(!isFinishing && !isDestroyed)
                        val uri = FileProvider.getUriForFile(this, "$packageName.orderfiles", file)
                        val intent = Intent(Intent.ACTION_VIEW).setDataAndType(uri, mime)
                        intent.addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                        startActivity(intent)
                        result.success(null)
                    } catch (_: ActivityNotFoundException) {
                        file.delete()
                        result.error("no-viewer", "No compatible viewer", null)
                    } catch (_: Exception) {
                        file.delete()
                        result.error("open-failed", "Cannot open file", null)
                    }
                }
            } catch (_: Exception) {
                temp?.delete()
                runOnUiThread { result.error("open-failed", "Cannot load file", null) }
            }
        }.start()
    }
}
