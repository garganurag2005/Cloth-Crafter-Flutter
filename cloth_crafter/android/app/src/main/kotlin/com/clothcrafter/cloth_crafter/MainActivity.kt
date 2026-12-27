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
  val prefs = getSharedPreferences("photo_consent", MODE_PRIVATE)
  MethodChannel(engine.dartExecutor.binaryMessenger, "cloth/photoConsent").setMethodCallHandler { call, result ->
   when (call.method) {
    "blocked" -> result.success(prefs.getBoolean("blocked", false))
    "setBlocked" -> {
     prefs.edit().putBoolean("blocked", call.arguments == true).apply()
     result.success(null)
    }
    else -> result.notImplemented()
   }
  }
  MethodChannel(engine.dartExecutor.binaryMessenger, "cloth/city").setMethodCallHandler { call, result ->
   if (call.method == "city") requestCity(result) else result.notImplemented()
  }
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
 private val ui = android.os.Handler(android.os.Looper.getMainLooper())
 private val geocoding = Executors.newSingleThreadExecutor()
 private var cityReply: MethodChannel.Result? = null
 private var listener: android.location.LocationListener? = null
 private var generation = 0
 private val expired = Runnable { finishCity(null, "timeout") }

 private fun stopUpdates() {
  listener?.let { current ->
   runCatching { (getSystemService(LOCATION_SERVICE) as android.location.LocationManager).removeUpdates(current) }
  }
  listener = null
 }

 private fun finishCity(city: String?, reason: String) {
  ui.removeCallbacks(expired)
  stopUpdates()
  val reply = cityReply ?: return
  cityReply = null
  generation++
  if (city.isNullOrBlank()) reply.error(reason, null, null) else reply.success(city)
 }

 private fun allowed() = androidx.core.content.ContextCompat.checkSelfPermission(this, android.Manifest.permission.ACCESS_COARSE_LOCATION) == android.content.pm.PackageManager.PERMISSION_GRANTED

 private fun requestCity(result: MethodChannel.Result) {
  if (cityReply != null) { result.error("busy", null, null); return }
  cityReply = result
  if (allowed()) locateCity()
  else androidx.core.app.ActivityCompat.requestPermissions(this, arrayOf(android.Manifest.permission.ACCESS_COARSE_LOCATION), 8462)
 }

 override fun onRequestPermissionsResult(requestCode: Int, permissions: Array<out String>, grantResults: IntArray) {
  super.onRequestPermissionsResult(requestCode, permissions, grantResults)
  if (requestCode != 8462 || cityReply == null) return
  if (allowed()) locateCity() else finishCity(null, if (shouldShowRequestPermissionRationale(android.Manifest.permission.ACCESS_COARSE_LOCATION)) "denied" else "settings")
 }

 @Suppress("DEPRECATION")
 @android.annotation.SuppressLint("MissingPermission")
 private fun locateCity() {
  if (!allowed()) { finishCity(null, "denied"); return }
  val manager = getSystemService(LOCATION_SERVICE) as android.location.LocationManager
  val provider = listOf("fused",android.location.LocationManager.NETWORK_PROVIDER).firstOrNull {
   manager.allProviders.contains(it) && manager.isProviderEnabled(it)
  }
  if (provider == null) { finishCity(null,"disabled"); return }
  if (!android.location.Geocoder.isPresent()) { finishCity(null,"unavailable"); return }
  val ticket = generation
  val callback = object : android.location.LocationListener {
   override fun onLocationChanged(location: android.location.Location) {
    if (generation != ticket || listener !== this) return
    stopUpdates()
    geocoding.execute {
     val city = runCatching {
      val address = android.location.Geocoder(applicationContext, java.util.Locale.ENGLISH)
       .getFromLocation(location.latitude, location.longitude, 1)?.firstOrNull()
      address?.locality ?: address?.subAdminArea
     }.getOrNull()
     ui.post { if (ticket == generation) finishCity(city,"unavailable") }
    }
   }
   override fun onStatusChanged(provider: String?, status: Int, extras: android.os.Bundle?) {}
   override fun onProviderEnabled(provider: String) {}
   override fun onProviderDisabled(provider: String) { if (listener === this) finishCity(null,"disabled") }
  }
  listener = callback
  ui.postDelayed(expired,20000)
  try {
   manager.requestLocationUpdates(provider,0L,0f,callback,android.os.Looper.getMainLooper())
  } catch (_: RuntimeException) { finishCity(null,"unavailable") }
 }
 override fun onStop() {
  if (listener != null) finishCity(null,"unavailable")
  super.onStop()
 }
 override fun onDestroy() { finishCity(null,"unavailable"); geocoding.shutdown();encoder.shutdown(); super.onDestroy() }
}