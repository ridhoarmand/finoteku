package id.ridhoarmand.finoteku

import android.app.Activity
import android.content.Intent
import android.os.Bundle
import es.antonborri.home_widget.HomeWidgetPlugin

/**
 * The widget's "+ Catat": notes the time of the tap and opens the app normally.
 * Flutter opens the add form for a tap from just now (lib/services/home_widget_service.dart).
 * Launching MainActivity with the "add" intent itself made that intent the task's base
 * intent, so every later restart of the app (after an update, or once Android had killed
 * it) opened the add form again.
 */
class AddFromWidgetActivity : Activity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        // "Catat" on an offer from a notification (OfferUi.kt) brings what to fill in
        val id = intent.getLongExtra(OfferUi.EXTRA_ID, 0)
        val offer = if (id == 0L) null else OfferStore.setState(this, id, Offer.OPENED)
        if (id != 0L) OfferUi.cancel(this, id)
        HomeWidgetPlugin.getData(this).edit()
            .putLong(KEY, System.currentTimeMillis())
            .putString(KEY_OFFER, offer?.let { OfferStore.write(it).toString() })
            .commit()
        startActivity(
            Intent(this, MainActivity::class.java)
                .setAction(Intent.ACTION_MAIN)
                .addCategory(Intent.CATEGORY_LAUNCHER)
                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK),
        )
        finish()
    }

    companion object {
        const val KEY = "add_requested_at"
        const val KEY_OFFER = "add_offer"
    }
}
