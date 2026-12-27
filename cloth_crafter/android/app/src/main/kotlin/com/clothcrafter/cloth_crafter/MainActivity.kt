package com.clothcrafter.cloth_crafter

import io.flutter.embedding.android.FlutterActivity

import android.graphics.Bitmap
import android.graphics.BitmapFactory
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayOutputStream
import java.util.concurrent.Executors

class MainActivity : FlutterActivity() {
 private val encoder = Executors.newSingleThreadExecutor()
 override fun configureFlutterEngine(engine: FlutterEngine) {
  super.configureFlutterEngine(engine)
  MethodChannel(engine.dartExecutor.binaryMessenger, "cloth/photos").setMethodCallHandler { call, result ->
   val input = call.arguments as? ByteArray
   if (call.method != "webp" || input == null) result.notImplemented()
   else encoder.execute {
    val output = runCatching {
     val options = BitmapFactory.Options().apply { inJustDecodeBounds = true }
     BitmapFactory.decodeByteArray(input, 0, input.size, options)
     if (options.outWidth !in 1..1600 || options.outHeight !in 1..1600) return@runCatching null
     val bitmap = BitmapFactory.decodeByteArray(input, 0, input.size) ?: return@runCatching null
     try {
      val buffer = ByteArrayOutputStream()
      @Suppress("DEPRECATION")
      if (bitmap.compress(Bitmap.CompressFormat.WEBP, 82, buffer)) buffer.toByteArray() else null
     } finally { bitmap.recycle() }
    }.getOrNull()
    runOnUiThread { result.success(output) }
   }
  }
 }
 override fun onDestroy() { encoder.shutdown(); super.onDestroy() }
}
