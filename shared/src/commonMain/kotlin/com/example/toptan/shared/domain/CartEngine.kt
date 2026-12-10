package com.example.toptan.shared.domain

import com.example.toptan.shared.model.SharedSepetOgesi
import com.example.toptan.shared.model.SharedSiparisKalemi
import com.example.toptan.shared.model.SharedUrun
import kotlin.math.max

data class CartUpdateResult(
    val items: List<SharedSepetOgesi>,
    val totalAmount: Double,
    val message: String? = null,
    val isError: Boolean = false
)

data class CheckoutValidationResult(
    val isValid: Boolean,
    val errorMessage: String? = null
)

object CartEngine {

    fun calculateTotal(items: List<SharedSepetOgesi>, discountRate: Double): Double {
        val clampedDiscount = discountRate.coerceIn(0.0, 100.0)
        val factor = 1.0 - (clampedDiscount / 100.0)
        return items.sumOf { item ->
            val discountedUnitPrice = item.urun.fiyat * factor
            discountedUnitPrice * item.secilenMiktar
        }
    }

    fun addItem(
        currentItems: List<SharedSepetOgesi>,
        product: SharedUrun,
        discountRate: Double
    ): CartUpdateResult {
        if (!product.aktifMi) {
            return CartUpdateResult(
                items = currentItems,
                totalAmount = calculateTotal(currentItems, discountRate),
                message = "Bu ürün şu anda satışta değil.",
                isError = true
            )
        }

        if (currentItems.isNotEmpty()) {
            val existingWholesalerId = currentItems.first().urun.toptanciId
            if (product.toptanciId != existingWholesalerId) {
                return CartUpdateResult(
                    items = currentItems,
                    totalAmount = calculateTotal(currentItems, discountRate),
                    message = "Sepetinizde farklı bir toptancıya ait ürün var. Lütfen önce mevcut sepetinizi temizleyin.",
                    isError = true
                )
            }
        }

        val minQuantity = max(1, product.minAlimMiktari)
        if (product.stok < minQuantity) {
            return CartUpdateResult(
                items = currentItems,
                totalAmount = calculateTotal(currentItems, discountRate),
                message = "Bu ürün için yeterli stok bulunmuyor.",
                isError = true
            )
        }

        val mutable = currentItems.toMutableList()
        val existingIndex = mutable.indexOfFirst { it.urun.id == product.id }

        if (existingIndex != -1) {
            val existing = mutable[existingIndex]
            val nextQuantity = existing.secilenMiktar + minQuantity
            if (nextQuantity > product.stok) {
                return CartUpdateResult(
                    items = currentItems,
                    totalAmount = calculateTotal(currentItems, discountRate),
                    message = "Stok limitine ulaştınız. Daha fazla ekleyemezsiniz.",
                    isError = true
                )
            }
            mutable[existingIndex] = existing.copy(secilenMiktar = nextQuantity)
        } else {
            mutable.add(SharedSepetOgesi(urun = product, secilenMiktar = minQuantity))
        }

        return CartUpdateResult(
            items = mutable,
            totalAmount = calculateTotal(mutable, discountRate),
            message = "${product.ad} sepete eklendi."
        )
    }

    fun incrementItem(
        currentItems: List<SharedSepetOgesi>,
        productId: String,
        discountRate: Double
    ): CartUpdateResult {
        var errorMsg: String? = null
        val updated = currentItems.map { item ->
            if (item.urun.id == productId) {
                if (item.secilenMiktar + 1 <= item.urun.stok) {
                    item.copy(secilenMiktar = item.secilenMiktar + 1)
                } else {
                    errorMsg = "Mevcut stok miktarını aşamazsınız."
                    item
                }
            } else {
                item
            }
        }
        return CartUpdateResult(
            items = updated,
            totalAmount = calculateTotal(updated, discountRate),
            message = errorMsg,
            isError = errorMsg != null
        )
    }

    fun decrementItem(
        currentItems: List<SharedSepetOgesi>,
        productId: String,
        discountRate: Double
    ): CartUpdateResult {
        val updated = currentItems.map { item ->
            val minQty = max(1, item.urun.minAlimMiktari)
            if (item.urun.id == productId && item.secilenMiktar > minQty) {
                item.copy(secilenMiktar = item.secilenMiktar - 1)
            } else {
                item
            }
        }
        return CartUpdateResult(
            items = updated,
            totalAmount = calculateTotal(updated, discountRate)
        )
    }

    fun removeItem(
        currentItems: List<SharedSepetOgesi>,
        productId: String,
        discountRate: Double
    ): CartUpdateResult {
        val updated = currentItems.filterNot { it.urun.id == productId }
        return CartUpdateResult(
            items = updated,
            totalAmount = calculateTotal(updated, discountRate)
        )
    }

    fun validateCheckout(
        items: List<SharedSepetOgesi>,
        minOrderAmount: Double,
        availableCreditLimit: Double,
        discountRate: Double
    ): CheckoutValidationResult {
        if (items.isEmpty()) {
            return CheckoutValidationResult(false, "Sepetiniz boş.")
        }
        val total = calculateTotal(items, discountRate)
        if (total < minOrderAmount) {
            return CheckoutValidationResult(
                false,
                "Bu toptancının minimum sipariş limiti ${minOrderAmount.toInt()} ₺'dir."
            )
        }
        if (total > availableCreditLimit) {
            return CheckoutValidationResult(
                false,
                "Cari limitiniz yetersiz! (Kalan Limit: ${availableCreditLimit.toInt()} ₺)"
            )
        }
        for (item in items) {
            if (item.secilenMiktar > item.urun.stok) {
                return CheckoutValidationResult(
                    false,
                    "${item.urun.ad} için yeterli stok kalmadı (Stok: ${item.urun.stok})."
                )
            }
        }
        return CheckoutValidationResult(true)
    }

    fun buildOrderSummary(items: List<SharedSepetOgesi>): String {
        return items.joinToString(", ") { "${it.secilenMiktar}x ${it.urun.ad}" }
    }

    fun buildOrderItems(items: List<SharedSepetOgesi>, discountRate: Double): List<SharedSiparisKalemi> {
        val factor = 1.0 - (discountRate.coerceIn(0.0, 100.0) / 100.0)
        return items.map { item ->
            SharedSiparisKalemi(
                urunId = item.urun.id,
                urunAdi = item.urun.ad,
                adet = item.secilenMiktar,
                birimFiyat = item.urun.fiyat * factor
            )
        }
    }

    fun reorderFromHistory(
        structuredItems: List<SharedSiparisKalemi>,
        legacySummary: String,
        catalogProducts: List<SharedUrun>,
        discountRate: Double
    ): CartUpdateResult {
        val activeCatalog = catalogProducts.filter { it.aktifMi && it.stok > 0 }
        val newCart = mutableListOf<SharedSepetOgesi>()
        var missingOrReduced = false

        val requestedPairs: List<Pair<String, Int>> = if (structuredItems.isNotEmpty()) {
            structuredItems.map { item ->
                val byId = activeCatalog.firstOrNull { it.id == item.urunId }
                val name = byId?.ad ?: item.urunAdi
                name to item.adet
            }
        } else {
            AnalyticsEngine.parseSummaryPairs(legacySummary)
        }

        for ((productName, oldQty) in requestedPairs) {
            val matched = activeCatalog.firstOrNull { it.ad.equals(productName, ignoreCase = true) }
            if (matched != null) {
                val minQty = max(1, matched.minAlimMiktari)
                var targetQty = if (oldQty > matched.stok) {
                    missingOrReduced = true
                    matched.stok
                } else {
                    oldQty
                }
                if (targetQty < minQty) {
                    targetQty = minQty
                }
                if (targetQty <= matched.stok) {
                    newCart.add(SharedSepetOgesi(matched, targetQty))
                } else {
                    missingOrReduced = true
                }
            } else {
                missingOrReduced = true
            }
        }

        return if (newCart.isNotEmpty()) {
            val msg = if (missingOrReduced) {
                "Sipariş sepete kopyalandı ancak bazı ürünler stokta olmadığı için eksik eklendi."
            } else {
                "Sipariş başarıyla sepetinize kopyalandı!"
            }
            CartUpdateResult(
                items = newCart,
                totalAmount = calculateTotal(newCart, discountRate),
                message = msg,
                isError = false
            )
        } else {
            CartUpdateResult(
                items = emptyList(),
                totalAmount = 0.0,
                message = "Bu siparişteki ürünlerin hiçbiri şu an stokta veya satışta değil.",
                isError = true
            )
        }
    }
}
