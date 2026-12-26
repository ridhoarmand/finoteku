package id.ridhoarmand.finoteku

import android.content.ComponentName
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.provider.Settings
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    /** Used by lib/features/notif_reader, in the "+ notif" APK only. */
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "finoteku/notif_reader").setMethodCallHandler { call, result ->
            when (call.method) {
                "status" -> result.success(
                    mapOf(
                        "listener" to Settings.Secure.getString(contentResolver, "enabled_notification_listeners")
                            .orEmpty().split(':').any { it.startsWith("$packageName/") },
                        "overlay" to Settings.canDrawOverlays(this),
                    ),
                )
                "apps" -> result.success(BankApps.all.distinctBy { it.slug }.map { mapOf("slug" to it.slug, "name" to it.name) })
                "log" -> result.success(OfferStore.json(this))
                "clearLog" -> result.success(OfferStore.clear(this))
                "sample" -> {
                    val now = System.currentTimeMillis()
                    val o = Offer(now, now, "sample", "sample", "BCA", "bca", 10_000, true, "Contoh", "Contoh")
                    OfferStore.save(this, OfferStore.load(this) + o)
                    result.success(OfferUi.show(this, o))
                }
                "openListener" -> result.success(openListenerSettings())
                "openOverlay" -> result.success(open(Settings.ACTION_MANAGE_OVERLAY_PERMISSION, packageUri = true))
                "openAppInfo" -> result.success(open(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, packageUri = true))
                else -> result.notImplemented()
            }
        }
    }

    private fun open(action: String, packageUri: Boolean = false) =
        startActivity(Intent(action).apply { if (packageUri) data = Uri.parse("package:$packageName") })

    private fun openListenerSettings() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            try {
                return startActivity(
                    Intent(Settings.ACTION_NOTIFICATION_LISTENER_DETAIL_SETTINGS).putExtra(
                        Settings.EXTRA_NOTIFICATION_LISTENER_COMPONENT_NAME,
                        ComponentName(this, NotifReaderService::class.java).flattenToString(),
                    ),
                )
            } catch (_: Exception) {
                // some phones lack this page: open the full list below
            }
        }
        open(Settings.ACTION_NOTIFICATION_LISTENER_SETTINGS)
    }
}
