package gh.boame.boame

import android.accessibilityservice.AccessibilityServiceInfo
import android.content.Context
import android.content.Intent
import android.provider.Settings
import android.view.KeyEvent
import android.view.accessibility.AccessibilityManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import org.json.JSONObject

class MainActivity : FlutterActivity() {
    private var channel: MethodChannel? = null
    private var listening = false
    private var lastEventAt = 0L

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "gh.boame/volume_keys")
        channel?.setMethodCallHandler { call, result ->
            when (call.method) {
                "startListening" -> {
                    listening = true
                    result.success(true)
                }
                "stopListening" -> {
                    listening = false
                    result.success(null)
                }
                "getPendingSosCategory" -> {
                    val prefs = getSharedPreferences("boame_volume_keys", Context.MODE_PRIVATE)
                    val value = prefs.getString("pending_sos_category", null)
                    prefs.edit().remove("pending_sos_category").apply()
                    result.success(value)
                }
                "clearPendingSosCategory" -> {
                    getSharedPreferences("boame_volume_keys", Context.MODE_PRIVATE)
                        .edit().remove("pending_sos_category").apply()
                    result.success(null)
                }
                "setPatterns" -> {
                    val raw = call.arguments?.toString()
                    if (raw != null) {
                        getSharedPreferences("boame_volume_keys", Context.MODE_PRIVATE)
                            .edit().putString("patterns", raw).apply()
                    }
                    result.success(null)
                }
                "isAccessibilityServiceEnabled" -> {
                    result.success(isAccessibilityServiceEnabled())
                }
                "openAccessibilitySettings" -> {
                    startActivity(Intent(Settings.ACTION_ACCESSIBILITY_SETTINGS).apply {
                        flags = Intent.FLAG_ACTIVITY_NEW_TASK
                    })
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }

        // Deliver an SOS request that arrived while Flutter was starting.
        val pending = intent?.getStringExtra("boame_sos_category")
        if (pending != null) {
            flutterEngine.dartExecutor.binaryMessenger.let { messenger ->
                MethodChannel(messenger, "gh.boame/volume_keys").invokeMethod("backgroundSos", pending)
            }
            intent.removeExtra("boame_sos_category")
        }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        val category = intent.getStringExtra("boame_sos_category")
        if (category != null) {
            channel?.invokeMethod("backgroundSos", category)
            intent.removeExtra("boame_sos_category")
        }
    }

    override fun onKeyDown(keyCode: Int, event: KeyEvent?): Boolean {
        if (listening && (keyCode == KeyEvent.KEYCODE_VOLUME_UP || keyCode == KeyEvent.KEYCODE_VOLUME_DOWN)) {
            val now = System.currentTimeMillis()
            if (now - lastEventAt > 120) {
                lastEventAt = now
                channel?.invokeMethod(
                    "volumeKey",
                    if (keyCode == KeyEvent.KEYCODE_VOLUME_UP) "up" else "down"
                )
            }
        }
        return super.onKeyDown(keyCode, event)
    }

    private fun isAccessibilityServiceEnabled(): Boolean {
        val enabled = Settings.Secure.getString(contentResolver, Settings.Secure.ENABLED_ACCESSIBILITY_SERVICES) ?: ""
        return enabled.contains(packageName)
    }
}
