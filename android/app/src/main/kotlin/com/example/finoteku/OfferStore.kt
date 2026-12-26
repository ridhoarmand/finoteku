package id.ridhoarmand.finoteku

import android.content.Context
import android.content.SharedPreferences
import es.antonborri.home_widget.HomeWidgetPlugin
import java.io.File
import org.json.JSONArray
import org.json.JSONObject

/** Today's offers, on this phone only: a file that Android never puts in a cloud backup. */
object OfferStore {
    /** Settings and labels, written by the app (lib/features/notif_reader). */
    fun prefs(c: Context): SharedPreferences = HomeWidgetPlugin.getData(c)

    private fun file(c: Context) = File(c.noBackupFilesDir, "notif_log.json")

    fun json(c: Context): String = file(c).takeIf { it.exists() }?.readText() ?: "[]"

    fun load(c: Context): List<Offer> = try {
        val a = JSONArray(json(c))
        List(a.length()) { read(a.getJSONObject(it)) }
    } catch (_: Exception) {
        emptyList() // a broken file only costs today's history
    }

    fun save(c: Context, log: List<Offer>) =
        file(c).writeText(JSONArray(log.takeLast(100).map(::write)).toString())

    fun clear(c: Context) {
        file(c).delete()
    }

    fun setState(c: Context, id: Long, state: String): Offer? {
        val log = load(c).map { if (it.id == id) it.copy(state = state) else it }
        save(c, log)
        return log.firstOrNull { it.id == id }
    }

    fun write(o: Offer): JSONObject = JSONObject()
        .put("id", o.id).put("time", o.time).put("key", o.key).put("pkg", o.pkg)
        .put("name", o.name).put("slug", o.slug).put("amount", o.amount).put("out", o.out)
        .put("merchant", o.merchant).put("text", o.text).put("state", o.state)
        .put("toName", o.toName).put("toSlug", o.toSlug)

    private fun read(j: JSONObject): Offer {
        fun str(k: String) = if (j.isNull(k)) null else j.getString(k)
        return Offer(
            id = j.getLong("id"), time = j.getLong("time"), key = j.getString("key"), pkg = j.getString("pkg"),
            name = j.getString("name"), slug = j.getString("slug"), amount = j.getLong("amount"),
            out = if (j.isNull("out")) null else j.getBoolean("out"),
            merchant = str("merchant"), text = j.getString("text"), state = j.getString("state"),
            toName = str("toName"), toSlug = str("toSlug"),
        )
    }
}
