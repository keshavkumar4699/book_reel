package app.sweatik2.cloro

import android.app.ActivityManager
import android.content.ContentValues
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.os.Environment
import android.os.StatFs
import android.provider.MediaStore
import android.provider.Settings
import android.view.WindowManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private var booksFolder: BooksFolder? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        // The folder books are imported from by themselves (BooksFolder.kt).
        booksFolder = BooksFolder(this).also {
            MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "app.cloro/books_folder").setMethodCallHandler(it)
        }
        // What the phone can run, for the Free plan's on-device AI
        // (lib/services/on_device_ai.dart): Android version, ABIs, memory, free space.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "app.cloro/device").setMethodCallHandler { call, result ->
            when (call.method) {
                "capability" -> {
                    val am = getSystemService(Context.ACTIVITY_SERVICE) as ActivityManager
                    val memory = ActivityManager.MemoryInfo()
                    am.getMemoryInfo(memory)
                    val free = try { StatFs(filesDir.absolutePath).availableBytes } catch (e: Exception) { 0L }
                    result.success(
                        mapOf(
                            "sdk" to Build.VERSION.SDK_INT,
                            "abis" to Build.SUPPORTED_ABIS.toList(),
                            "totalRam" to memory.totalMem,
                            "freeBytes" to free,
                            "lowRam" to am.isLowRamDevice,
                        )
                    )
                }
                else -> result.notImplemented()
            }
        }
        // A shared card saved to the gallery (lib/services/gallery.dart), in
        // Pictures/Cloro. Android 10+ needs no permission to add pictures.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "app.cloro/gallery").setMethodCallHandler { call, result ->
            when (call.method) {
                "savePng" -> {
                    if (Build.VERSION.SDK_INT < 29) {
                        result.error("unsupported", "Saving to the gallery needs Android 10 or newer", null)
                        return@setMethodCallHandler
                    }
                    try {
                        val bytes = call.argument<ByteArray>("bytes")!!
                        val values = ContentValues().apply {
                            put(MediaStore.Images.Media.DISPLAY_NAME, call.argument<String>("name") ?: "cloro.png")
                            put(MediaStore.Images.Media.MIME_TYPE, "image/png")
                            put(MediaStore.Images.Media.RELATIVE_PATH, Environment.DIRECTORY_PICTURES + "/Cloro")
                            put(MediaStore.Images.Media.IS_PENDING, 1)
                        }
                        val uri = contentResolver.insert(MediaStore.Images.Media.EXTERNAL_CONTENT_URI, values)
                            ?: throw IllegalStateException("The gallery can't take pictures")
                        contentResolver.openOutputStream(uri)?.use { it.write(bytes) }
                            ?: throw IllegalStateException("The picture can't be written")
                        values.clear()
                        values.put(MediaStore.Images.Media.IS_PENDING, 0)
                        contentResolver.update(uri, values, null, null)
                        result.success(uri.toString())
                    } catch (e: Exception) {
                        result.error("failed", e.message, null)
                    }
                }
                else -> result.notImplemented()
            }
        }
        systemLinks(flutterEngine)
        // The screen stays on while reels are read aloud hands-free
        // (lib/services/screen_awake.dart): a phone that timed out would stop
        // them turning.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "app.cloro/screen").setMethodCallHandler { call, result ->
            when (call.method) {
                "keepOn" -> {
                    if (call.arguments == true) {
                        window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
                    } else {
                        window.clearFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
                    }
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
    }

    // Leaving the app on purpose (lib/services/system_links.dart): a web page
    // (where to find DRM-free books, Google Play's payment settings) or
    // Cloro's notification settings, when reminders were refused.
    private fun systemLinks(flutterEngine: FlutterEngine) {
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "app.cloro/system").setMethodCallHandler { call, result ->
            try {
                when (call.method) {
                    "openUrl" -> {
                        val url = call.arguments as String
                        if (!url.startsWith("https://")) {
                            result.error("refused", "Only https links open", null)
                            return@setMethodCallHandler
                        }
                        startActivity(Intent(Intent.ACTION_VIEW, Uri.parse(url)).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
                        result.success(true)
                    }
                    "notificationSettings" -> {
                        val intent = if (Build.VERSION.SDK_INT >= 26) {
                            Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS).putExtra(Settings.EXTRA_APP_PACKAGE, packageName)
                        } else {
                            Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.fromParts("package", packageName, null))
                        }
                        startActivity(intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
                        result.success(true)
                    }
                    else -> result.notImplemented()
                }
            } catch (e: Exception) {
                // No app to open it with: the Dart side says so.
                result.success(false)
            }
        }
    }

    // Android's folder picker answers here.
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (booksFolder?.onActivityResult(requestCode, resultCode, data) == true) return
        super.onActivityResult(requestCode, resultCode, data)
    }
}
