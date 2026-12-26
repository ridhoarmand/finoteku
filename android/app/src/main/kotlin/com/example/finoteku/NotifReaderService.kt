package id.ridhoarmand.finoteku

import android.app.Notification
import android.content.pm.ApplicationInfo
import android.service.notification.NotificationListenerService
import android.service.notification.StatusBarNotification

/**
 * Reads bank and e-wallet notifications and offers to record the transaction. Declared only in
 * the "+ notif" APK (src/notif). Everything stays on the phone; nothing is saved to the account
 * until the user saves the form.
 */
class NotifReaderService : NotificationListenerService() {
    override fun onNotificationPosted(sbn: StatusBarNotification) {
        try {
            read(sbn)
        } catch (e: Exception) {
            // one odd notification must not stop the reader; no content in the log
            android.util.Log.e("NotifReader", "skipped a notification: ${e.javaClass.simpleName}")
        }
    }

    private fun read(sbn: StatusBarNotification) {
        val app = appOf(sbn) ?: return
        val prefs = OfferStore.prefs(this)
        if (!prefs.getBoolean(KEY_ON, false) || !prefs.getBoolean("signed_in", false)) return
        if (app.slug in prefs.getString(KEY_OFF_APPS, "").orEmpty().split(',')) return
        val n = sbn.notification
        if (n.flags and (Notification.FLAG_GROUP_SUMMARY or Notification.FLAG_ONGOING_EVENT) != 0) return

        val title = n.extras.getCharSequence(Notification.EXTRA_TITLE)?.toString().orEmpty()
        val body = (n.extras.getCharSequence(Notification.EXTRA_BIG_TEXT) ?: n.extras.getCharSequence(Notification.EXTRA_TEXT))
            ?.toString().orEmpty()
        val money = NotifParser.parse(title, body, app.eWallet) ?: return

        val log = OfferStore.load(this)
        val now = System.currentTimeMillis()
        val d = OfferRules.decide(
            log,
            Offer(
                id = maxOf(now, (log.maxOfOrNull { it.id } ?: 0) + 1),
                time = now, key = sbn.key, pkg = app.pkg, name = app.name, slug = app.slug,
                amount = money.amount, out = money.out, merchant = money.merchant, text = "$title\n$body".trim(),
            ),
        )
        OfferStore.save(this, d.log)
        d.show?.let { OfferUi.show(this, it) }
    }

    private fun appOf(sbn: StatusBarNotification): BankApp? {
        // debug builds: `adb shell cmd notification post -t Title bca "text"` stands in for a bank app
        val debug = applicationInfo.flags and ApplicationInfo.FLAG_DEBUGGABLE != 0
        if (debug && sbn.packageName == "com.android.shell") return BankApps.all.find { it.slug == sbn.tag }
        return BankApps.byPkg[sbn.packageName]
    }

    companion object {
        const val KEY_ON = "notif_on"
        const val KEY_OFF_APPS = "notif_off_apps"
    }
}
