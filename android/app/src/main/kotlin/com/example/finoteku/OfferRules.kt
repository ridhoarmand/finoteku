package id.ridhoarmand.finoteku

/** One notification with money in it, kept for a day. */
data class Offer(
    val id: Long,
    val time: Long,
    val key: String, // Android's notification key
    val pkg: String,
    val name: String,
    val slug: String,
    val amount: Long,
    val out: Boolean?,
    val merchant: String?,
    val text: String,
    val state: String = OFFERED,
    // both set: money moved from [slug] to [toSlug], a transfer between own wallets
    val toName: String? = null,
    val toSlug: String? = null,
) {
    companion object {
        const val OFFERED = "offered"
        const val DUPLICATE = "dup" // another notification of a transaction already offered
        const val UNKNOWN = "unknown" // direction not clear: listed, not offered
        const val OPENED = "opened"
        const val DISMISSED = "dismissed"
    }
}

/** What to do with a new notification: null [show] = no popup. */
data class Decision(val log: List<Offer>, val show: Offer?)

/** One popup per transaction, however many notifications announce it. No Android here: tested on the JVM. */
object OfferRules {
    const val DAY = 24 * 60 * 60 * 1000L
    private const val WINDOW = 10 * 60 * 1000L
    private const val UPDATE = 2 * 60 * 1000L

    fun decide(log: List<Offer>, new: Offer): Decision {
        val kept = log.filter { new.time - it.time < DAY }
        // the very same notification posted again (an update, or the app refreshing its list)
        if (kept.any { it.pkg == new.pkg && it.text == new.text && (it.key == new.key || new.time - it.time < WINDOW) }) {
            return Decision(kept, null)
        }
        if (new.out == null) return Decision(kept + new.copy(state = Offer.UNKNOWN), null)

        val same = kept.filter { it.state != Offer.UNKNOWN && it.amount == new.amount && new.time - it.time < WINDOW }
        val duplicate = same.any {
            when {
                // already joined into a transfer: any more news of either wallet is the same money
                it.toSlug != null -> it.pkg != new.pkg && (new.slug == it.slug || new.slug == it.toSlug) || it.key == new.key
                it.out != new.out -> false
                it.pkg != new.pkg -> true
                // same app: its notification was rewritten ("diproses" → "berhasil")
                else -> it.key == new.key && new.time - it.time < UPDATE
            }
        }
        if (duplicate) return Decision(kept + new.copy(state = Offer.DUPLICATE), null)

        // out of one wallet and into another: a top-up, not an expense plus an income
        val other = same.lastOrNull {
            it.toSlug == null && it.out != new.out && it.slug != new.slug && it.state != Offer.DUPLICATE
        } ?: return (kept + new).let { Decision(it, new) }
        val seen = new.copy(state = Offer.DUPLICATE)
        if (other.state != Offer.OFFERED) return Decision(kept + seen, null) // already answered
        val (from, to) = if (new.out) new to other else other to new
        val joined = other.copy(
            out = true, pkg = from.pkg, name = from.name, slug = from.slug,
            toName = to.name, toSlug = to.slug, merchant = null,
        )
        return Decision(kept.map { if (it.id == other.id) joined else it } + seen, joined)
    }
}
