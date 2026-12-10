package com.example.toptan.shared.domain

import com.example.toptan.shared.model.OrderStatus
import com.example.toptan.shared.model.SharedSiparis
import com.example.toptan.shared.model.SharedSiparisKalemi

data class RankedProductStat(
    val urunAdi: String,
    val toplamAdet: Int
)

data class RankedCustomerStat(
    val sirketUnvani: String,
    val toplamCiro: Double
)

data class DashboardStats(
    val totalRevenue: Double,
    val pendingOrderCount: Int,
    val topProducts: List<RankedProductStat>,
    val topCustomers: List<RankedCustomerStat>
)

object AnalyticsEngine {

    private val summaryRegex = Regex("(\\d+)x\\s(.*?)(?:,|$)")

    fun parseSummaryPairs(summary: String): List<Pair<String, Int>> {
        if (summary.isBlank()) return emptyList()
        return summaryRegex.findAll(summary).mapNotNull { match ->
            val qty = match.groupValues[1].toIntOrNull() ?: return@mapNotNull null
            val name = match.groupValues[2].trim()
            if (name.isEmpty()) null else name to qty
        }.toList()
    }

    fun extractOrderItems(order: SharedSiparis): List<SharedSiparisKalemi> {
        if (order.kalemler.isNotEmpty()) return order.kalemler
        return parseSummaryPairs(order.siparisOzeti).map { (name, qty) ->
            SharedSiparisKalemi(urunAdi = name, adet = qty)
        }
    }

    fun calculateDashboardStats(orders: List<SharedSiparis>): DashboardStats {
        var totalRevenue = 0.0
        var pendingCount = 0

        val customerRevenue = mutableMapOf<String, Double>()
        val productCounts = mutableMapOf<String, Int>()

        for (order in orders) {
            val status = order.status
            if (status == OrderStatus.CANCELLED) continue

            if (status == OrderStatus.DELIVERED) {
                totalRevenue += order.toplamTutar
            } else if (status.isActivePending) {
                pendingCount++
            }

            val company = order.sirketUnvani.ifBlank { "Belirtilmemiş Şirket" }
            customerRevenue[company] = (customerRevenue[company] ?: 0.0) + order.toplamTutar

            for (item in extractOrderItems(order)) {
                val name = item.urunAdi.trim()
                if (name.isNotEmpty() && item.adet > 0) {
                    productCounts[name] = (productCounts[name] ?: 0) + item.adet
                }
            }
        }

        val topProducts = productCounts.entries
            .sortedByDescending { it.value }
            .take(3)
            .map { RankedProductStat(it.key, it.value) }

        val topCustomers = customerRevenue.entries
            .sortedByDescending { it.value }
            .take(3)
            .map { RankedCustomerStat(it.key, it.value) }

        return DashboardStats(
            totalRevenue = totalRevenue,
            pendingOrderCount = pendingCount,
            topProducts = topProducts,
            topCustomers = topCustomers
        )
    }
}
