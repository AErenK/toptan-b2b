package com.example.toptan.shared

import com.example.toptan.shared.domain.AnalyticsEngine
import com.example.toptan.shared.domain.CartEngine
import com.example.toptan.shared.domain.CsvProductParser
import com.example.toptan.shared.domain.VipTierCalculator
import com.example.toptan.shared.model.OrderStatus
import com.example.toptan.shared.model.SharedSepetOgesi
import com.example.toptan.shared.model.SharedSiparis
import com.example.toptan.shared.model.SharedSiparisKalemi
import com.example.toptan.shared.model.SharedUrun
import com.example.toptan.shared.model.VipTier
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertTrue

class SharedDomainTests {

    @Test
    fun analyticsExcludesCancelledOrdersFromPendingAndRevenue() {
        val orders = listOf(
            SharedSiparis(
                siparisId = "1",
                sirketUnvani = "A Market",
                siparisOzeti = "2x Çay",
                toplamTutar = 1000.0,
                durum = OrderStatus.DELIVERED.raw
            ),
            SharedSiparis(
                siparisId = "2",
                sirketUnvani = "B Market",
                siparisOzeti = "3x Şeker",
                toplamTutar = 500.0,
                durum = OrderStatus.PREPARING.raw
            ),
            SharedSiparis(
                siparisId = "3",
                sirketUnvani = "C Market",
                siparisOzeti = "5x Yağ",
                toplamTutar = 2500.0,
                durum = OrderStatus.CANCELLED.raw
            )
        )

        val stats = AnalyticsEngine.calculateDashboardStats(orders)
        assertEquals(1000.0, stats.totalRevenue)
        assertEquals(1, stats.pendingOrderCount)
        assertEquals(2, stats.topCustomers.size)
    }

    @Test
    fun csvParserHandlesQuotedCommasAndSetsAktifMiTrue() {
        val lines = listOf(
            "\uFEFFAd,Fiyat,MinAlim,Stok,Kategori",
            "\"Zeytinyağı, Sızma 5L\",850.50,2,20,Gıda",
            "BozukSatir"
        )
        val result = CsvProductParser.parse(lines, toptanciId = "t1", timestamp = 12345L)
        assertEquals(1, result.products.size)
        assertEquals(1, result.skippedRows)
        val product = result.products.first()
        assertEquals("Zeytinyağı, Sızma 5L", product.ad)
        assertEquals(850.50, product.fiyat)
        assertTrue(product.aktifMi)
    }

    @Test
    fun cartEngineAppliesVipDiscountAndValidatesMinLimit() {
        val product = SharedUrun(
            id = "u1",
            toptanciId = "t1",
            ad = "Un 25kg",
            fiyat = 1000.0,
            minAlimMiktari = 2,
            stok = 10,
            aktifMi = true
        )
        val addRes = CartEngine.addItem(emptyList(), product, discountRate = 10.0)
        assertFalse(addRes.isError)
        assertEquals(1800.0, addRes.totalAmount)

        val checkoutFail = CartEngine.validateCheckout(
            items = addRes.items,
            minOrderAmount = 2000.0,
            availableCreditLimit = 5000.0,
            discountRate = 10.0
        )
        assertFalse(checkoutFail.isValid)

        val checkoutOk = CartEngine.validateCheckout(
            items = addRes.items,
            minOrderAmount = 1500.0,
            availableCreditLimit = 5000.0,
            discountRate = 10.0
        )
        assertTrue(checkoutOk.isValid)
    }

    @Test
    fun reorderUsesStructuredItemsAndClampsToAvailableStock() {
        val catalog = listOf(
            SharedUrun(id = "u1", toptanciId = "t1", ad = "Kahve", fiyat = 200.0, minAlimMiktari = 1, stok = 3, aktifMi = true)
        )
        val oldItems = listOf(
            SharedSiparisKalemi(urunId = "u1", urunAdi = "Kahve", adet = 5, birimFiyat = 180.0)
        )
        val res = CartEngine.reorderFromHistory(oldItems, "", catalog, discountRate = 0.0)
        assertFalse(res.isError)
        assertEquals(1, res.items.size)
        assertEquals(3, res.items.first().secilenMiktar)
    }

    @Test
    fun vipCalculatorSupportsDynamicMaxLimitAboveFiftyThousand() {
        val summary = VipTierCalculator.calculate(availableLimit = 80_000.0, configuredMaxLimit = 100_000.0)
        assertEquals(100_000.0, summary.maxLimit)
        assertEquals(20_000.0, summary.usedLimit)
        assertEquals(20, summary.usagePercentage)
        assertEquals(VipTier.GOLD, summary.tier)
    }
}
