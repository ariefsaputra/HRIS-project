package com.aufanajah.absensi

import android.Manifest
import android.app.Activity
import android.content.ContentProviderOperation
import android.content.ContentUris
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Handler
import android.os.Looper
import android.provider.CalendarContract
import android.provider.CalendarContract.Calendars
import android.provider.CalendarContract.Events
import android.provider.CalendarContract.Reminders
import android.provider.Settings
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.util.TimeZone
import java.util.concurrent.Executors

/**
 * Menulis acara pengumuman ke Google Calendar di ponsel; Google yang menyinkronkannya ke akun.
 *
 * Setiap acara membawa id pengumuman di deskripsinya, supaya tidak ganda setelah aplikasi dipasang
 * ulang. Id yang sudah ditulis juga dicatat, supaya acara yang dihapus karyawan tidak muncul lagi.
 */
class CalendarSync(private val activity: Activity) {
    private val executor = Executors.newSingleThreadExecutor()
    private val mainThread = Handler(Looper.getMainLooper())
    private var pending: Pair<MethodCall, MethodChannel.Result>? = null

    fun attach(messenger: BinaryMessenger) {
        MethodChannel(messenger, CHANNEL).setMethodCallHandler { call, result ->
            if (call.method == "sync") start(call, result) else result.notImplemented()
        }
    }

    /** Mengembalikan false bila hasil izin ini milik plugin lain. */
    fun onPermissionResult(requestCode: Int, grantResults: IntArray): Boolean {
        if (requestCode != PERMISSION_REQUEST) return false
        // Hasil kosong berarti dialog terputus, bukan ditolak.
        if (grantResults.isNotEmpty()) preferences().edit().putBoolean(ASKED, true).apply()
        val (call, result) = pending ?: return true
        pending = null
        if (hasPermission()) write(call, result) else result.success(mapOf("status" to "denied"))
        return true
    }

    private fun start(call: MethodCall, result: MethodChannel.Result) {
        if (hasPermission()) return write(call, result)
        val userAsked = call.argument<Boolean>("ask") == true
        val asked = preferences().getBoolean(ASKED, false)
        val hasNewEvent = events(call).any { it["cancelled"] != true }
        when {
            pending != null || !(userAsked || (!asked && hasNewEvent)) -> result.success(mapOf("status" to "denied"))
            // Android tidak lagi menampilkan dialognya, jadi izin hanya bisa diberikan di pengaturan.
            asked && PERMISSIONS.none(activity::shouldShowRequestPermissionRationale) -> {
                activity.startActivity(
                    Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.fromParts("package", activity.packageName, null)),
                )
                result.success(mapOf("status" to "denied"))
            }
            else -> {
                pending = call to result
                activity.requestPermissions(PERMISSIONS, PERMISSION_REQUEST)
            }
        }
    }

    private fun write(call: MethodCall, result: MethodChannel.Result) {
        executor.execute {
            val outcome = runCatching { writeEvents(call.argument<String>("email"), events(call)) }
            mainThread.post {
                outcome.fold(result::success) { result.error("calendar_failed", it.javaClass.simpleName, null) }
            }
        }
    }

    private fun writeEvents(email: String?, events: List<Map<String, Any?>>): Map<String, String> {
        val (cancelled, active) = events.partition { it["cancelled"] == true }
        cancelled.forEach { event ->
            find(event["id"] as String).forEach { resolver().delete(ContentUris.withAppendedId(Events.CONTENT_URI, it), null, null) }
        }
        val (calendarId, account) = googleCalendar(email) ?: return mapOf("status" to "no_account")
        val written = preferences().getStringSet(WRITTEN, emptySet()).orEmpty().toMutableSet()
        active.forEach { event ->
            val id = event["id"] as String
            if (id in written) return@forEach
            if (find(id).isEmpty()) insert(calendarId, id, event)
            written += id
            preferences().edit().putStringSet(WRITTEN, written.toSet()).apply()
        }
        return mapOf("status" to "synced", "account" to account)
    }

    /** Kalender utama akun Google yang tersinkron; akun dengan email HRIS didahulukan. */
    private fun googleCalendar(email: String?): Pair<Long, String>? {
        val calendars = mutableListOf<Pair<Long, String>>()
        resolver().query(
            Calendars.CONTENT_URI,
            arrayOf(Calendars._ID, Calendars.ACCOUNT_NAME),
            "${Calendars.ACCOUNT_TYPE} = ? AND ${Calendars.OWNER_ACCOUNT} = ${Calendars.ACCOUNT_NAME}" +
                " AND ${Calendars.SYNC_EVENTS} = 1 AND ${Calendars.CALENDAR_ACCESS_LEVEL} >= ${Calendars.CAL_ACCESS_CONTRIBUTOR}",
            arrayOf("com.google"),
            "${Calendars._ID} ASC",
        )?.use { while (it.moveToNext()) calendars += it.getLong(0) to it.getString(1) }
        return calendars.firstOrNull { it.second.equals(email, ignoreCase = true) } ?: calendars.firstOrNull()
    }

    private fun find(id: String): List<Long> {
        val ids = mutableListOf<Long>()
        resolver().query(
            Events.CONTENT_URI,
            arrayOf(Events._ID),
            "${Events.DESCRIPTION} LIKE ? AND ${Events.DELETED} != 1",
            arrayOf("%${reference(id)}%"),
            null,
        )?.use { while (it.moveToNext()) ids += it.getLong(0) }
        return ids
    }

    private fun insert(calendarId: Long, id: String, event: Map<String, Any?>) {
        val start = (event["start"] as Number).toLong()
        val timezone = (event["timezone"] as String?)?.takeIf { it in TimeZone.getAvailableIDs() } ?: TimeZone.getDefault().id
        val operations = arrayListOf(
            ContentProviderOperation.newInsert(Events.CONTENT_URI)
                .withValue(Events.CALENDAR_ID, calendarId)
                .withValue(Events.TITLE, event["title"])
                .withValue(Events.DESCRIPTION, "${event["body"]}\n\n${reference(id)}")
                .withValue(Events.EVENT_LOCATION, event["location"])
                .withValue(Events.DTSTART, start)
                .withValue(Events.DTEND, (event["end"] as Number).toLong())
                .withValue(Events.EVENT_TIMEZONE, timezone)
                .build(),
        )
        (event["remind"] as Number?)?.let {
            operations += ContentProviderOperation.newInsert(Reminders.CONTENT_URI)
                .withValueBackReference(Reminders.EVENT_ID, 0)
                .withValue(Reminders.MINUTES, (start - it.toLong()) / 60_000)
                .withValue(Reminders.METHOD, Reminders.METHOD_ALERT)
                .build()
        }
        resolver().applyBatch(CalendarContract.AUTHORITY, operations)
    }

    private fun events(call: MethodCall) = call.argument<List<Map<String, Any?>>>("events").orEmpty()

    private fun reference(id: String) = "Ref HRIS: $id"

    private fun hasPermission() =
        PERMISSIONS.all { activity.checkSelfPermission(it) == PackageManager.PERMISSION_GRANTED }

    private fun resolver() = activity.contentResolver

    private fun preferences() = activity.getSharedPreferences("calendar_sync", Context.MODE_PRIVATE)

    private companion object {
        const val CHANNEL = "orvanta/calendar"
        const val PERMISSION_REQUEST = 7301
        const val ASKED = "asked"
        const val WRITTEN = "written"
        val PERMISSIONS = arrayOf(Manifest.permission.READ_CALENDAR, Manifest.permission.WRITE_CALENDAR)
    }
}
