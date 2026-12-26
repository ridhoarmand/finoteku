package id.ridhoarmand.finoteku

/** An app whose notifications are read. [slug] is its idn-finlogos logo, used to find the wallet. */
data class BankApp(val pkg: String, val name: String, val slug: String, val eWallet: Boolean = false)

object BankApps {
    /** Package names checked on the Play Store. */
    val all = listOf(
        BankApp("com.bca", "BCA", "bca"),
        BankApp("com.bca.mybca.omni.android", "BCA", "bca"),
        BankApp("com.bcadigital.blu", "blu", "blu-bca"),
        BankApp("id.bmri.livin", "Mandiri", "mandiri"),
        BankApp("id.co.bri.brimo", "BRI", "bri"),
        BankApp("id.bni.wondr", "BNI", "bni"),
        BankApp("com.bsm.activity2", "BSI", "bsi"),
        BankApp("id.co.btn.mobilebanking.android", "BTN", "btn"),
        BankApp("id.co.cimbniaga.mobile.android", "CIMB Niaga", "cimb-niaga"),
        BankApp("net.myinfosys.PermataMobileX", "Permata", "permata"),
        BankApp("com.ocbcnisp.onemobileapp", "OCBC", "ocbc-nisp"),
        BankApp("com.btpn.dc", "Jenius", "jenius"),
        BankApp("com.jago.digitalBanking", "Jago", "jago"),
        BankApp("id.co.bankbkemobile.digitalbank", "SeaBank", "seabank"),
        BankApp("com.gojek.gopay", "GoPay", "gopay", eWallet = true),
        BankApp("com.gojek.app", "GoPay", "gopay", eWallet = true),
        BankApp("ovo.id", "OVO", "ovo", eWallet = true),
        BankApp("id.dana", "DANA", "dana", eWallet = true),
        BankApp("com.shopeepay.id", "ShopeePay", "shopee-pay", eWallet = true),
        BankApp("com.shopee.id", "ShopeePay", "shopee-pay", eWallet = true),
    )
    val byPkg = all.associateBy { it.pkg }
}

/** Money read from a notification. [out]: true = spent, false = received, null = not sure (no offer). */
data class ParsedMoney(val amount: Long, val out: Boolean?, val merchant: String?)

/**
 * Reads the wording of Indonesian bank and e-wallet notifications. No Android here: tested on
 * the JVM. Unsure means "not sure", never a guess: such a text is only listed in the history.
 * shortcut: the wording is an estimate, not taken from real samples of each bank; add the
 * real texts to NotifParserTest as users send them (the history page has a copy button).
 */
object NotifParser {
    private fun re(s: String) = Regex(s, RegexOption.IGNORE_CASE)

    private val amount = re("""(?:\brp|\bidr)\.?\s*(\d[\d.,]*)""")
    /** Amounts after these words are not the transaction itself. */
    private val notTheAmount = re("""(saldo|biaya|admin|fee|limit|cashback|bonus|diskon|hemat|minimal|min\.?)[^.\d]{0,18}$""")

    // one-time codes: never offered and never stored
    private val secret = re("""\botp\b|kode (verifikasi|rahasia|akses|otorisasi)|\bpin\b|\bpassword\b|kata sandi""")
    private val notDone = re("""gagal|ditolak|dibatalkan|kedaluwarsa|kadaluarsa|menunggu|pending|sedang (di)?proses|belum (dibayar|berhasil|selesai)|failed|declined""")
    private val reminder = re("""jatuh tempo|pengingat|jangan lupa|segera (bayar|lunasi)|tagihan (kamu|anda|bulan)|akan (di|jatuh)""")
    private val promo = re("""promo|diskon|voucher|kupon|undian|hadiah|hingga|s\.?/d|mulai dari|pinjaman|ajukan|klaim|dapatkan|menangkan|buruan|\byuk\b|gratis""")
    private val cashback = re("""cashback|bonus|poin|coins?\b""")
    private val done = re("""berhasil|sukses|telah|successful""")

    private val inSure = re("""(dana|uang|transfer|saldo) masuk|(menerima|terima) (uang|dana|transfer|saldo|rp|idr|pembayaran)|dikreditkan|(ke|kepada) (rekening )?(kamu|anda)\b|refund|pengembalian dana|you received""")
    private val inMaybe = re("""diterima|menerima|incoming|credited|received|\bcr\b""")
    private val outMaybe = re("""pembayaran|membayar|\bbayar\b|transfer|mengirim|\bkirim\b|debit|didebit|penarikan|tarik tunai|pembelian|belanja|\bqris\b|transaksi|payment|purchase|\bsent\b|\bpaid\b|\bdb\b|(uang|dana) keluar""")
    private val topUp = re("""top[ -]?up|isi (ulang )?saldo""")

    private const val STOP = """(?=\s+(?:sebesar|senilai|pada|berhasil|sukses|telah|tanggal|tgl|dengan|via|menggunakan|rp|idr|sudah|jam|pukul)\b|\s*[.,;:!()\n]|\s*$)"""
    private val toWhom = Regex("""(?i:\b(?:di|ke|kepada|at|to))\s+([A-Z0-9][^\n.,;:!()]{1,39}?)(?i:$STOP)""")
    private val fromWhom = Regex("""(?i:\b(?:dari|from))\s+([A-Z0-9][^\n.,;:!()]{1,39}?)(?i:$STOP)""")

    /** Null when it holds no amount or is a one-time code. */
    fun parse(title: String, body: String, eWallet: Boolean): ParsedMoney? {
        val text = "$title\n$body"
        if (secret.containsMatchIn(text)) return null
        val money = amount.findAll(text)
            .filter { !notTheAmount.containsMatchIn(text.substring(maxOf(0, it.range.first - 30), it.range.first)) }
            .mapNotNull { rupiah(it.groupValues[1]) }
            .firstOrNull { it > 0 } ?: return null
        val out = direction(text, eWallet)
        return ParsedMoney(money, out, out?.let { merchant(text, it) })
    }

    private fun direction(text: String, eWallet: Boolean): Boolean? = when {
        notDone.containsMatchIn(text) || reminder.containsMatchIn(text) || promo.containsMatchIn(text) -> null
        cashback.containsMatchIn(text) && !done.containsMatchIn(text) -> null
        inSure.containsMatchIn(text) -> false
        // in the e-wallet's own app a top-up comes in; in the bank's app it goes out
        topUp.containsMatchIn(text) -> !eWallet
        else -> {
            val i = inMaybe.containsMatchIn(text)
            val o = outMaybe.containsMatchIn(text)
            if (i == o) null else o
        }
    }

    private fun merchant(text: String, out: Boolean): String? = (if (out) toWhom else fromWhom).findAll(text)
        .map { it.groupValues[1].trim() }
        .firstOrNull { m -> m.any(Char::isLetter) && !re("""^(rekening|kamu|anda|rp|idr|no\b)""").containsMatchIn(m) }

    /** "50.000", "50.000,00", "50,000.00" and "50000" are all fifty thousand. */
    private fun rupiah(s: String): Long? =
        s.trimEnd('.', ',').replace(Regex("""[.,]\d{2}$"""), "").filter(Char::isDigit).toLongOrNull()
}
