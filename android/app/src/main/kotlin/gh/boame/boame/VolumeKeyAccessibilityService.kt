package gh.boame.boame

import android.accessibilityservice.AccessibilityService
import android.accessibilityservice.AccessibilityServiceInfo
import android.content.Context
import android.content.Intent
import android.os.Handler
import android.os.Looper
import android.view.KeyEvent
import org.json.JSONObject

/**
 * Background volume-key SOS detector.
 *
 * Android only delivers hardware key events to an Activity while it is in the
 * foreground. This accessibility service is the supported way to observe those
 * keys while the screen is locked or BoaMe is not open. It must be enabled
 * manually by the user in Android Accessibility settings.
 *
 * Matching is exact: a pattern only fires when the recorded presses equal the
 * configured sequence, and a further press within the confirmation window
 * cancels the alert.
 */
class VolumeKeyAccessibilityService : AccessibilityService() {
    private val prefs by lazy { getSharedPreferences("boame_volume_keys", Context.MODE_PRIVATE) }
    private val recent = mutableListOf<Pair<String, Long>>()
    private val lock = Any()
    private val handler = Handler(Looper.getMainLooper())
    private var pendingCategory: String? = null

    private val firePending = Runnable {
        val category = pendingCategory
        pendingCategory = null
        if (category != null) {
            synchronized(lock) { recent.clear() }
            triggerSos(category)
        }
    }

    override fun onServiceConnected() {
        super.onServiceConnected()
        // Guard against a null serviceInfo (seen on some OEM/Android versions):
        // applying flags to null throws and causes Android to disable the
        // service immediately after the user enables it. The XML config already
        // requests key-event filtering, so this is only a best-effort refresh.
        val info = serviceInfo ?: return
        info.flags = info.flags or AccessibilityServiceInfo.FLAG_REQUEST_FILTER_KEY_EVENTS
        serviceInfo = info
    }

    override fun onKeyEvent(event: KeyEvent): Boolean {
        // Count one press per ACTION_DOWN and let the system keep adjusting volume.
        if (event.action != KeyEvent.ACTION_DOWN) return false
        if (event.keyCode != KeyEvent.KEYCODE_VOLUME_UP && event.keyCode != KeyEvent.KEYCODE_VOLUME_DOWN) {
            return false
        }

        val direction = if (event.keyCode == KeyEvent.KEYCODE_VOLUME_UP) "up" else "down"
        val now = System.currentTimeMillis()

        synchronized(lock) {
            // Every new press cancels a pending alert; this is what makes the
            // extra fourth press cancel a recognised three-press pattern.
            handler.removeCallbacks(firePending)
            pendingCategory = null

            if (recent.isNotEmpty() && now - recent.last().second > PATTERN_WINDOW_MS) {
                recent.clear()
            }
            recent.add(direction to now)

            val patterns = loadPatterns()
            val maxLength = patterns.values.fold(0) { max, sequence ->
                if (sequence.size > max) sequence.size else max
            }
            if (recent.size > maxLength + 1) recent.removeAt(0)

            val directions = recent.map { it.first }

            val exact = patterns.entries.firstOrNull { (_, sequence) ->
                sequence.isNotEmpty() &&
                    sequence.size == directions.size &&
                    directions == sequence
            }
            if (exact != null) {
                pendingCategory = exact.key
                handler.postDelayed(firePending, CONFIRM_DELAY_MS)
                return false
            }

            val isPrefix = patterns.values.any { sequence ->
                sequence.size > directions.size && directions == sequence.take(directions.size)
            }
            if (!isPrefix) {
                // Not a valid pattern and not the start of one: discard.
                recent.clear()
            }
        }
        return false
    }

    private fun loadPatterns(): Map<String, List<String>> {
        val raw = prefs.getString("patterns", null)
        val defaults = mapOf(
            "police" to listOf("up", "up", "up"),
            "ambulance" to listOf("down", "down", "down"),
            "fire" to listOf("up", "up", "down"),
            "other" to listOf("down", "down", "up")
        )
        if (raw.isNullOrBlank()) return defaults
        return try {
            val json = JSONObject(raw)
            val result = mutableMapOf<String, List<String>>()
            val keys = json.keys()
            while (keys.hasNext()) {
                val key = keys.next()
                val arr = json.optJSONArray(key) ?: continue
                val seq = (0 until arr.length()).map { arr.optString(it) }
                if (seq.isNotEmpty()) result[key] = seq
            }
            if (result.isEmpty()) defaults else result
        } catch (_: Exception) {
            defaults
        }
    }

    private fun triggerSos(category: String) {
        // Store the request so Flutter can pick it up if it is already running.
        prefs.edit().putString(PENDING_CATEGORY_KEY, category).apply()

        // Launch BoaMe. Accessibility services are trusted to start an activity
        // in response to a user-initiated hardware-key gesture.
        val intent = Intent(this, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or
                Intent.FLAG_ACTIVITY_CLEAR_TOP or
                Intent.FLAG_ACTIVITY_SINGLE_TOP
            putExtra(INTENT_EXTRA_CATEGORY, category)
        }
        startActivity(intent)
    }

    override fun onAccessibilityEvent(event: android.view.accessibility.AccessibilityEvent?) = Unit

    override fun onInterrupt() = Unit

    override fun onDestroy() {
        handler.removeCallbacks(firePending)
        super.onDestroy()
    }

    companion object {
        private const val PATTERN_WINDOW_MS = 1800L
        private const val CONFIRM_DELAY_MS = 900L
        const val PENDING_CATEGORY_KEY = "pending_sos_category"
        const val INTENT_EXTRA_CATEGORY = "boame_sos_category"
    }
}
