package com.example.toptan.shared.domain

import com.example.toptan.shared.model.VipSummary
import com.example.toptan.shared.model.VipTier
import kotlin.math.max

object VipTierCalculator {

    private const val DEFAULT_BASE_LIMIT = 50_000.0

    fun calculate(availableLimit: Double, configuredMaxLimit: Double? = null): VipSummary {
        val effectiveMax = max(
            configuredMaxLimit?.takeIf { it > 0.0 } ?: DEFAULT_BASE_LIMIT,
            availableLimit
        )
        val clampedAvailable = availableLimit.coerceIn(0.0, effectiveMax)
        val used = (effectiveMax - clampedAvailable).coerceAtLeast(0.0)
        val ratio = if (effectiveMax > 0.0) (used / effectiveMax).coerceIn(0.0, 1.0) else 0.0
        val percentage = (ratio * 100.0).toInt()

        val tier = when {
            used >= 30_000.0 -> VipTier.PLATINUM
            used >= 15_000.0 -> VipTier.GOLD
            else -> VipTier.SILVER
        }

        return VipSummary(
            tier = tier,
            maxLimit = effectiveMax,
            availableLimit = clampedAvailable,
            usedLimit = used,
            usagePercentage = percentage
        )
    }
}
