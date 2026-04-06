package ru.joraly.flutter_gallery

import android.Manifest
import android.app.Activity
import android.content.Intent
import android.content.pm.PackageManager
import android.location.Location
import android.location.LocationListener
import android.location.LocationManager
import android.net.Uri
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.provider.OpenableColumns
import android.provider.Settings
import androidx.core.content.ContextCompat
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.FileOutputStream

class MainActivity : FlutterActivity() {
    private var pendingAudioResult: MethodChannel.Result? = null
    private var pendingPermissionResult: MethodChannel.Result? = null
    private var pendingServiceResult: MethodChannel.Result? = null
    private var pendingLocationResult: MethodChannel.Result? = null
    private var activeLocationListener: LocationListener? = null

    companion object {
        private const val REQUEST_PICK_AUDIO = 1001
        private const val REQUEST_LOCATION_PERMISSION = 1002
        private const val REQUEST_LOCATION_SETTINGS = 1003
    }

    private val mainHandler = Handler(Looper.getMainLooper())
    private val locationTimeout = Runnable {
        val result = pendingLocationResult ?: return@Runnable
        pendingLocationResult = null
        clearLocationListener()
        result.error("location_timeout", "Timed out while waiting for location", null)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "flutter_gallery/audio_picker",
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "pickAudio" -> openAudioPicker(result)
                else -> result.notImplemented()
            }
        }

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "flutter_gallery/location",
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "serviceEnabled" -> result.success(isLocationEnabled())
                "requestService" -> requestLocationService(result)
                "hasPermission" -> result.success(permissionStatus())
                "requestPermission" -> requestLocationPermission(result)
                "getLocation" -> getCurrentLocation(result)
                else -> result.notImplemented()
            }
        }
    }

    private fun openAudioPicker(result: MethodChannel.Result) {
        if (pendingAudioResult != null) {
            result.error("audio_picker_busy", "Audio picker is already active", null)
            return
        }

        pendingAudioResult = result
        val intent = Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
            addCategory(Intent.CATEGORY_OPENABLE)
            type = "audio/*"
        }
        startActivityForResult(intent, REQUEST_PICK_AUDIO)
    }

    private fun handleAudioPicked(uri: Uri?) {
        val result = pendingAudioResult ?: return
        pendingAudioResult = null

        if (uri == null) {
            result.success(null)
            return
        }

        try {
            val displayName = resolveDisplayName(uri)
            val targetFile = copyAudioToInternalStorage(uri, displayName)
            val title = targetFile.nameWithoutExtension.ifBlank { "audio" }

            result.success(
                mapOf(
                    "path" to targetFile.absolutePath,
                    "title" to title,
                ),
            )
        } catch (exception: Exception) {
            result.error("audio_picker_failed", exception.message, null)
        }
    }

    private fun copyAudioToInternalStorage(uri: Uri, displayName: String): File {
        val directory = File(filesDir, "audio")
        directory.mkdirs()

        val extension = displayName.substringAfterLast('.', "mp3")
        val safeName = displayName
            .substringBeforeLast('.', displayName)
            .replace(Regex("[^A-Za-z0-9_-]"), "_")
            .ifBlank { "audio" }

        val targetFile = File(
            directory,
            "${System.currentTimeMillis()}_${safeName}.$extension",
        )

        contentResolver.openInputStream(uri)?.use { input ->
            FileOutputStream(targetFile).use { output ->
                input.copyTo(output)
            }
        } ?: throw IllegalStateException("Unable to read selected audio file")

        return targetFile
    }

    private fun resolveDisplayName(uri: Uri): String {
        contentResolver.query(uri, arrayOf(OpenableColumns.DISPLAY_NAME), null, null, null)
            ?.use { cursor ->
                if (cursor.moveToFirst()) {
                    val columnIndex = cursor.getColumnIndex(OpenableColumns.DISPLAY_NAME)
                    if (columnIndex != -1) {
                        val name = cursor.getString(columnIndex)
                        if (!name.isNullOrBlank()) {
                            return name
                        }
                    }
                }
            }

        return uri.lastPathSegment ?: "audio_${System.currentTimeMillis()}.mp3"
    }

    private fun permissionStatus(): String {
        val fineGranted = ContextCompat.checkSelfPermission(
            this,
            Manifest.permission.ACCESS_FINE_LOCATION,
        ) == PackageManager.PERMISSION_GRANTED
        val coarseGranted = ContextCompat.checkSelfPermission(
            this,
            Manifest.permission.ACCESS_COARSE_LOCATION,
        ) == PackageManager.PERMISSION_GRANTED

        return if (fineGranted || coarseGranted) "granted" else "denied"
    }

    private fun requestLocationPermission(result: MethodChannel.Result) {
        if (permissionStatus() == "granted") {
            result.success("granted")
            return
        }

        if (pendingPermissionResult != null) {
            result.error("permission_busy", "Permission request is already active", null)
            return
        }

        pendingPermissionResult = result
        requestPermissions(
            arrayOf(Manifest.permission.ACCESS_FINE_LOCATION),
            REQUEST_LOCATION_PERMISSION,
        )
    }

    private fun requestLocationService(result: MethodChannel.Result) {
        if (isLocationEnabled()) {
            result.success(true)
            return
        }

        if (pendingServiceResult != null) {
            result.error("location_service_busy", "Location service request is already active", null)
            return
        }

        pendingServiceResult = result
        startActivityForResult(
            Intent(Settings.ACTION_LOCATION_SOURCE_SETTINGS),
            REQUEST_LOCATION_SETTINGS,
        )
    }

    private fun isLocationEnabled(): Boolean {
        val locationManager = getSystemService(LOCATION_SERVICE) as LocationManager
        return locationManager.isProviderEnabled(LocationManager.GPS_PROVIDER) ||
            locationManager.isProviderEnabled(LocationManager.NETWORK_PROVIDER)
    }

    @Suppress("MissingPermission", "DEPRECATION")
    private fun getCurrentLocation(result: MethodChannel.Result) {
        if (permissionStatus() != "granted") {
            result.error("location_permission_denied", "Location permission is not granted", null)
            return
        }

        if (!isLocationEnabled()) {
            result.error("location_disabled", "Location service is disabled", null)
            return
        }

        if (pendingLocationResult != null) {
            result.error("location_busy", "Location request is already active", null)
            return
        }

        val locationManager = getSystemService(LOCATION_SERVICE) as LocationManager
        val provider = when {
            locationManager.isProviderEnabled(LocationManager.GPS_PROVIDER) ->
                LocationManager.GPS_PROVIDER
            locationManager.isProviderEnabled(LocationManager.NETWORK_PROVIDER) ->
                LocationManager.NETWORK_PROVIDER
            else -> null
        }

        if (provider == null) {
            result.error("location_disabled", "No active location provider found", null)
            return
        }

        pendingLocationResult = result

        try {
            val lastKnownLocation = locationManager.getLastKnownLocation(provider)
            if (lastKnownLocation != null) {
                completeLocationRequest(lastKnownLocation)
                return
            }

            val listener = object : LocationListener {
                override fun onLocationChanged(location: Location) {
                    completeLocationRequest(location)
                }

                override fun onProviderDisabled(provider: String) = Unit

                override fun onProviderEnabled(provider: String) = Unit

                override fun onStatusChanged(
                    provider: String?,
                    status: Int,
                    extras: Bundle?,
                ) = Unit
            }

            activeLocationListener = listener
            mainHandler.postDelayed(locationTimeout, 10000)
            locationManager.requestSingleUpdate(provider, listener, Looper.getMainLooper())
        } catch (exception: Exception) {
            pendingLocationResult = null
            clearLocationListener()
            result.error("location_failed", exception.message, null)
        }
    }

    private fun completeLocationRequest(location: Location) {
        val result = pendingLocationResult ?: return
        pendingLocationResult = null
        clearLocationListener()
        result.success(
            mapOf(
                "latitude" to location.latitude,
                "longitude" to location.longitude,
            ),
        )
    }

    private fun clearLocationListener() {
        mainHandler.removeCallbacks(locationTimeout)
        val listener = activeLocationListener ?: return
        val locationManager = getSystemService(LOCATION_SERVICE) as LocationManager
        locationManager.removeUpdates(listener)
        activeLocationListener = null
    }

    @Deprecated("Deprecated in Activity")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)

        when (requestCode) {
            REQUEST_PICK_AUDIO -> {
                handleAudioPicked(
                    if (resultCode == Activity.RESULT_OK) data?.data else null,
                )
            }

            REQUEST_LOCATION_SETTINGS -> {
                pendingServiceResult?.success(isLocationEnabled())
                pendingServiceResult = null
            }
        }
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)

        if (requestCode != REQUEST_LOCATION_PERMISSION) {
            return
        }

        val granted = grantResults.isNotEmpty() &&
            grantResults[0] == PackageManager.PERMISSION_GRANTED
        pendingPermissionResult?.success(if (granted) "granted" else "denied")
        pendingPermissionResult = null
    }
}
