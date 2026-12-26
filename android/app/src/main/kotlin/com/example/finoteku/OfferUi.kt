package id.ridhoarmand.finoteku

import android.annotation.SuppressLint
import android.app.KeyguardManager
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.res.Configuration
import android.graphics.Color
import android.graphics.PixelFormat
import android.graphics.Typeface
import android.graphics.drawable.GradientDrawable
import android.os.Handler
import android.os.Looper
import android.provider.Settings
import android.util.TypedValue
import android.view.Gravity
import android.view.View
import android.view.WindowManager
import android.widget.Button
import android.widget.LinearLayout
import android.widget.TextView
import java.text.NumberFormat
import java.util.Locale

/** The offer itself: a heads-up notification, or a card over the app in use (the user's choice). */
object OfferUi {
    const val KEY_WINDOW = "notif_window"
    const val EXTRA_ID = "offer_id"
    private const val CHANNEL = "notif_offer"
    private const val WINDOW_MS = 20_000L

    private val main = Handler(Looper.getMainLooper())
    private var window: Pair<Offer, View>? = null

    fun show(c: Context, o: Offer) {
        val app = c.applicationContext
        val locked = app.getSystemService(KeyguardManager::class.java).isKeyguardLocked
        if (OfferStore.prefs(app).getBoolean(KEY_WINDOW, false) && !locked && Settings.canDrawOverlays(app)) {
            main.post { showWindow(app, o) }
        } else {
            notify(app, o)
        }
    }

    fun cancel(c: Context, id: Long) = c.getSystemService(NotificationManager::class.java).cancel(noteId(id))

    private fun noteId(id: Long) = (id % Int.MAX_VALUE).toInt()

    /** Labels come from the app in its own language; Indonesian until it has run once. */
    private fun label(c: Context, key: String, fallback: String) = OfferStore.prefs(c).getString(key, null) ?: fallback

    private fun title(c: Context, o: Offer): String {
        val rp = "Rp " + NumberFormat.getIntegerInstance(Locale.forLanguageTag("id-ID")).format(o.amount)
        return when {
            o.toName != null -> "${o.name} → ${o.toName}: $rp"
            o.out == true -> "${o.name}: ${label(c, "nr_out", "keluar")} $rp"
            else -> "${o.name}: ${label(c, "nr_in", "masuk")} $rp"
        }
    }

    private fun body(c: Context, o: Offer) =
        listOfNotNull(o.merchant, label(c, "nr_ask", "Catat di Finoteku?")).joinToString(" · ")

    private fun recordIntent(c: Context, o: Offer) = Intent(c, AddFromWidgetActivity::class.java)
        .putExtra(EXTRA_ID, o.id).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)

    private fun notify(c: Context, o: Offer) {
        val nm = c.getSystemService(NotificationManager::class.java)
        nm.createNotificationChannel(
            NotificationChannel(CHANNEL, label(c, "nr_title", "Catat dari notifikasi"), NotificationManager.IMPORTANCE_HIGH),
        )
        val flags = PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT
        val record = PendingIntent.getActivity(c, noteId(o.id), recordIntent(c, o), flags)
        val ignore = PendingIntent.getBroadcast(
            c, noteId(o.id), Intent(c, OfferReceiver::class.java).putExtra(EXTRA_ID, o.id), flags,
        )
        nm.notify(
            noteId(o.id),
            Notification.Builder(c, CHANNEL)
                .setSmallIcon(R.drawable.ic_stat_notification)
                .setContentTitle(title(c, o))
                .setContentText(body(c, o))
                .setContentIntent(record)
                .setDeleteIntent(ignore)
                .setAutoCancel(true)
                .setOnlyAlertOnce(true) // turned into a transfer: update it, no second popup
                .setVisibility(Notification.VISIBILITY_PRIVATE) // amounts stay off the lock screen
                .addAction(Notification.Action.Builder(null, label(c, "nr_record", "Catat"), record).build())
                .addAction(Notification.Action.Builder(null, label(c, "nr_ignore", "Abaikan"), ignore).build())
                .build(),
        )
    }

    @SuppressLint("SetTextI18n")
    private fun showWindow(c: Context, o: Offer) {
        // a newer offer takes the window; the one still in it is not lost (unless it became this one)
        window?.let { (old, _) -> close(c); if (old.id != o.id) notify(c, old) }

        fun dp(v: Int) = TypedValue.applyDimension(TypedValue.COMPLEX_UNIT_DIP, v.toFloat(), c.resources.displayMetrics).toInt()
        val dark = c.resources.configuration.uiMode and Configuration.UI_MODE_NIGHT_MASK == Configuration.UI_MODE_NIGHT_YES
        val ink = if (dark) Color.WHITE else Color.rgb(28, 27, 25)
        fun text(s: String, size: Float, bold: Boolean) = TextView(c).apply {
            text = s
            textSize = size
            setTextColor(ink)
            if (bold) setTypeface(typeface, Typeface.BOLD)
        }
        fun button(s: String, tap: () -> Unit) = Button(c, null, android.R.attr.borderlessButtonStyle).apply {
            text = s
            isAllCaps = false
            setTextColor(if (dark) Color.rgb(143, 176, 255) else Color.rgb(31, 95, 191))
            setOnClickListener { close(c); tap() }
        }
        val card = LinearLayout(c).apply {
            orientation = LinearLayout.VERTICAL
            setPadding(dp(18), dp(16), dp(10), dp(6))
            elevation = dp(8).toFloat()
            background = GradientDrawable().apply {
                cornerRadius = dp(18).toFloat()
                setColor(if (dark) Color.rgb(38, 37, 35) else Color.WHITE)
                setStroke(dp(1), if (dark) Color.rgb(70, 68, 64) else Color.rgb(222, 219, 212))
            }
            addView(text(title(c, o), 16f, true))
            addView(text(body(c, o), 14f, false))
            addView(
                LinearLayout(c).apply {
                    gravity = Gravity.END
                    addView(button(label(c, "nr_ignore", "Abaikan")) { OfferStore.setState(c, o.id, Offer.DISMISSED) })
                    addView(button(label(c, "nr_record", "Catat")) { c.startActivity(recordIntent(c, o)) })
                },
            )
        }
        val params = WindowManager.LayoutParams(
            minOf(c.resources.displayMetrics.widthPixels - dp(24), dp(440)),
            WindowManager.LayoutParams.WRAP_CONTENT,
            WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY,
            // the app below keeps its keyboard and every touch outside the card
            WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE or WindowManager.LayoutParams.FLAG_NOT_TOUCH_MODAL,
            PixelFormat.TRANSLUCENT,
        ).apply {
            gravity = Gravity.TOP or Gravity.CENTER_HORIZONTAL
            y = dp(48)
        }
        try {
            c.getSystemService(WindowManager::class.java).addView(card, params)
        } catch (_: Exception) {
            return notify(c, o) // permission withdrawn in between
        }
        window = o to card
        // not answered: leave it in the notification shade instead of losing it
        main.postDelayed({ if (window?.second === card) { close(c); notify(c, o) } }, WINDOW_MS)
    }

    private fun close(c: Context) {
        val view = window?.second ?: return
        window = null
        try {
            c.getSystemService(WindowManager::class.java).removeView(view)
        } catch (_: IllegalArgumentException) {
            // already gone
        }
    }
}

/** "Abaikan", or the offer swiped away. */
class OfferReceiver : BroadcastReceiver() {
    override fun onReceive(c: Context, i: Intent) {
        val id = i.getLongExtra(OfferUi.EXTRA_ID, 0)
        OfferStore.setState(c, id, Offer.DISMISSED)
        OfferUi.cancel(c, id)
    }
}
