package id.ridhoarmand.finoteku

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.SharedPreferences
import android.net.Uri
import android.os.Build
import android.view.View
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetPlugin
import es.antonborri.home_widget.HomeWidgetProvider
import java.time.LocalDate
import java.time.temporal.ChronoUnit

/**
 * Home-screen widget: balance with an eye to hide every amount, this month's in/out,
 * the 3 latest transactions and "+ Catat". The app writes the data
 * (lib/services/home_widget_service.dart); the eye and the day labels are handled here,
 * so they work without opening the app.
 */
class FinotekuWidget : HomeWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: SharedPreferences,
    ) {
        for (id in appWidgetIds) {
            appWidgetManager.updateAppWidget(id, views(context, widgetData))
        }
    }

    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action != ACTION_TOGGLE_AMOUNTS) return super.onReceive(context, intent)
        val data = HomeWidgetPlugin.getData(context)
        data.edit().putBoolean(KEY_HIDDEN, !data.getBoolean(KEY_HIDDEN, false)).apply()
        val manager = AppWidgetManager.getInstance(context)
        onUpdate(context, manager, manager.getAppWidgetIds(ComponentName(context, FinotekuWidget::class.java)), data)
    }

    private fun views(context: Context, data: SharedPreferences) =
        RemoteViews(context.packageName, R.layout.finoteku_widget).apply {
            fun label(key: String, fallback: String) = data.getString(key, null) ?: fallback
            val today = LocalDate.now()
            val hidden = data.getBoolean(KEY_HIDDEN, false)
            fun amount(text: String?) = if (hidden) "Rp ••••••" else text ?: "Rp 0"
            // Android 12+: pass the colour resource, so the launcher picks the light or
            // dark value (resolving it here always gave the light one: dark text on dark).
            fun textColor(viewId: Int, colorRes: Int) =
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) setColorStateList(viewId, "setTextColor", colorRes)
                else setTextColor(viewId, context.getColor(colorRes))

            setOnClickPendingIntent(R.id.widget_root, launch(context, null, 0))
            setOnClickPendingIntent(R.id.widget_add, launch(context, Uri.parse("finoteku://add"), 1))
            setOnClickPendingIntent(R.id.widget_eye, toggle(context))
            setImageViewResource(R.id.widget_eye, if (hidden) R.drawable.ic_widget_eye_off else R.drawable.ic_widget_eye)
            setTextViewText(R.id.widget_add, "+ " + label("w_add", "Catat"))

            if (!data.getBoolean("signed_in", false)) {
                setTextViewText(R.id.widget_balance, "Finoteku")
                setTextViewText(R.id.widget_income, "")
                setTextViewText(R.id.widget_expense, "")
                setTextViewText(R.id.widget_empty, "Buka app untuk masuk")
                setViewVisibility(R.id.widget_empty, View.VISIBLE)
                for (row in ROWS) setViewVisibility(row[0], View.GONE)
                setViewVisibility(R.id.widget_last, View.GONE)
                return@apply
            }

            setTextViewText(R.id.widget_balance_label, label("w_balance", "Saldo"))
            setTextViewText(R.id.widget_balance, amount(data.getString("balance", null)))
            setTextViewText(R.id.widget_income, "↓ " + label("w_income", "Masuk") + " " + amount(data.getString("month_income", null)))
            setTextViewText(R.id.widget_expense, "↑ " + label("w_expense", "Keluar") + " " + amount(data.getString("month_expense", null)))
            setTextViewText(R.id.widget_month, label("w_month", "Bulan ini"))

            // "Hari ini" / "Kemarin" are worked out here so they stay right as days pass
            fun dayLabel(iso: String?, formatted: String?): String {
                val day = iso?.takeIf { it.isNotEmpty() }?.let(LocalDate::parse) ?: return formatted ?: ""
                return when (ChronoUnit.DAYS.between(day, today)) {
                    0L -> label("w_last_today", "hari ini").replaceFirstChar { it.uppercase() }
                    1L -> label("w_last_yesterday", "kemarin").replaceFirstChar { it.uppercase() }
                    else -> formatted ?: day.toString()
                }
            }

            val count = data.getInt("tx_count", 0)
            setTextViewText(R.id.widget_empty, label("w_empty", "Belum ada transaksi"))
            setViewVisibility(R.id.widget_empty, if (count == 0) View.VISIBLE else View.GONE)
            for ((i, row) in ROWS.withIndex()) {
                val (rowId, titleId, dateId, amountId) = row
                if (i >= count) {
                    setViewVisibility(rowId, View.GONE)
                    continue
                }
                setViewVisibility(rowId, View.VISIBLE)
                setTextViewText(titleId, data.getString("tx${i}_title", "") ?: "")
                setTextViewText(dateId, dayLabel(data.getString("tx${i}_day", null), data.getString("tx${i}_date", null)))
                setTextViewText(amountId, if (hidden) "••••" else data.getString("tx${i}_amount", "") ?: "")
                val income = data.getBoolean("tx${i}_income", false)
                textColor(amountId, if (income) R.color.widget_income else R.color.widget_text)
            }

            // nudge only after two days or more without a record
            val last = data.getString("last_entry_day", "")?.takeIf { it.isNotEmpty() }?.let(LocalDate::parse)
            val days = last?.let { ChronoUnit.DAYS.between(it, today) }
            if (days != null && days >= 2) {
                val ago = label("w_last_days", "{n} hari lalu").replace("{n}", days.toString())
                setTextViewText(R.id.widget_last, label("w_last", "Terakhir dicatat") + ": " + ago)
                setViewVisibility(R.id.widget_last, View.VISIBLE)
            } else {
                setViewVisibility(R.id.widget_last, View.GONE)
            }
        }

    /** Opens MainActivity; with [uri], home_widget hands it to Flutter (widgetClicked). */
    private fun launch(context: Context, uri: Uri?, requestCode: Int): PendingIntent {
        val intent = Intent(context, MainActivity::class.java).apply {
            if (uri != null) {
                action = "es.antonborri.home_widget.action.LAUNCH"
                data = uri
            }
        }
        return PendingIntent.getActivity(
            context, requestCode, intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
    }

    /** The eye: a broadcast back to this provider, handled in [onReceive]. */
    private fun toggle(context: Context): PendingIntent = PendingIntent.getBroadcast(
        context, 2,
        Intent(context, FinotekuWidget::class.java).setAction(ACTION_TOGGLE_AMOUNTS),
        PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
    )

    companion object {
        private const val ACTION_TOGGLE_AMOUNTS = "id.ridhoarmand.finoteku.TOGGLE_AMOUNTS"
        private const val KEY_HIDDEN = "amounts_hidden"

        /** Per transaction row: row, title, date, amount view ids. */
        private val ROWS = listOf(
            listOf(R.id.tx0_row, R.id.tx0_title, R.id.tx0_date, R.id.tx0_amount),
            listOf(R.id.tx1_row, R.id.tx1_title, R.id.tx1_date, R.id.tx1_amount),
            listOf(R.id.tx2_row, R.id.tx2_title, R.id.tx2_date, R.id.tx2_amount),
        )
    }
}
