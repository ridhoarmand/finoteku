package id.ridhoarmand.finoteku

import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test

class NotifReaderTest {
    private fun parse(body: String, title: String = "", eWallet: Boolean = false) = NotifParser.parse(title, body, eWallet)

    // --- reading the text

    @Test fun moneyOut() {
        for ((text, expected) in listOf(
            "Pembayaran QRIS berhasil sebesar Rp 25.000 di KOPI KENANGAN pada 26/12" to ParsedMoney(25_000, true, "KOPI KENANGAN"),
            "Transfer Rp1.250.000,00 ke BUDI SANTOSO berhasil" to ParsedMoney(1_250_000, true, "BUDI SANTOSO"),
            "Transaksi debit IDR 50,000.00 di INDOMARET. Saldo Rp 900.000" to ParsedMoney(50_000, true, "INDOMARET"),
            "Biaya admin Rp 2.500, transfer Rp 100.000 ke 1234567890 sukses" to ParsedMoney(100_000, true, null),
            "Pembayaran Rp 20.000 berhasil. Kamu dapat cashback Rp 500" to ParsedMoney(20_000, true, null),
        )) assertEquals(text, expected, parse(text))
    }

    @Test fun moneyIn() {
        for ((text, expected) in listOf(
            "Dana masuk Rp 500.000 dari ANDI WIJAYA" to ParsedMoney(500_000, false, "ANDI WIJAYA"),
            "Kamu menerima transfer Rp75.000 dari Siti pada 10:00" to ParsedMoney(75_000, false, "Siti"),
            "Budi mengirim Rp 10.000 ke kamu" to ParsedMoney(10_000, false, null),
        )) assertEquals(text, expected, parse(text))
    }

    @Test fun topUpDependsOnWhoseAppSaysIt() {
        assertEquals(true, parse("Top up GoPay Rp 100.000 berhasil")?.out)
        assertEquals(false, parse("Top up Rp 100.000 berhasil", eWallet = true)?.out)
    }

    @Test fun neverOffered() {
        for (text in listOf(
            "Promo! Diskon hingga Rp 50.000 untuk pembayaran QRIS",
            "Pembayaran Rp 50.000 gagal",
            "Transfer Rp 50.000 sedang diproses",
            "Tagihan kamu Rp 300.000 jatuh tempo besok, segera bayar",
            "Ada kabar soal Rp 50.000 kamu",
        )) assertNull(text, parse(text)?.out)
    }

    @Test fun codesAndTextsWithoutMoneyAreDropped() {
        assertNull(parse("Kode OTP 123456 untuk transaksi Rp 50.000"))
        assertNull(parse("Ada perangkat baru masuk ke akunmu"))
        assertNull(parse("Saldo Rp 900.000"))
    }

    // --- one offer per transaction

    private var log = emptyList<Offer>()
    private var n = 0L

    private fun post(slug: String, out: Boolean?, min: Int, amount: Long = 50_000, text: String = "t${n + 1}", key: String = "k${n + 1}", pkg: String = slug): Offer? {
        val o = Offer(++n, min * 60_000L, key, pkg, slug, slug, amount, out, null, text)
        return OfferRules.decide(log, o).also { log = it.log }.show
    }

    @Test fun sameNotificationAgain() {
        assertEquals(1L, post("bca", true, 0, text = "a", key = "k")?.id)
        assertNull(post("bca", true, 1, text = "a", key = "k")) // refreshed
        assertNull(post("bca", true, 300, text = "a", key = "k")) // still in the list hours later
    }

    @Test fun rewrittenNotificationIsOneOffer() {
        post("bca", true, 0, text = "a", key = "k")
        assertNull(post("bca", true, 1, text = "b", key = "k"))
    }

    @Test fun twoAppsOneTransaction() {
        post("bca", true, 0)
        assertNull(post("bca", true, 1, pkg = "mybca"))
        assertNull(post("gopay", true, 2))
        assertEquals(4L, post("gopay", true, 20)?.id) // much later: another purchase
    }

    @Test fun sameAppTwicePayingTheSameAmount() {
        post("bca", true, 0)
        assertEquals(2L, post("bca", true, 1)?.id)
        assertEquals(3L, post("bca", true, 1, amount = 60_000)?.id)
    }

    @Test fun topUpBecomesOneTransferWhicheverComesFirst() {
        for (outFirst in listOf(true, false)) {
            log = emptyList()
            val first = if (outFirst) post("bca", true, 0) else post("gopay", false, 0)
            val t = if (outFirst) post("gopay", false, 1) else post("bca", true, 1)
            assertEquals(listOf(first!!.id, "bca", "gopay", true), listOf(t!!.id, t.slug, t.toSlug, t.out))
            // the same money announced once more by the other app of either wallet
            assertNull(post("bca", true, 2, pkg = "mybca"))
            assertNull(post("gopay", false, 2, pkg = "gojek"))
        }
    }

    @Test fun answeredOfferIsNotAskedAgainAsTransfer() {
        val o = post("bca", true, 0)!!
        log = log.map { if (it.id == o.id) it.copy(state = Offer.OPENED) else it }
        assertNull(post("gopay", false, 1))
        assertEquals(Offer.DUPLICATE, log.last().state)
    }

    @Test fun unclearIsListedNotOffered() {
        assertNull(post("bca", null, 0))
        assertEquals(Offer.UNKNOWN, log.single().state)
        assertEquals(2L, post("gopay", true, 1)?.id) // and does not hide a real one
    }

    @Test fun historyLastsADay() {
        post("bca", true, 0)
        post("bca", true, 25 * 60)
        assertEquals(1, log.size)
    }
}
