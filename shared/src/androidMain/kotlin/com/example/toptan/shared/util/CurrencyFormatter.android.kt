package com.example.toptan.shared.util

import java.text.NumberFormat
import java.util.Locale

actual object CurrencyFormatter {
    actual fun formatTRY(amount: Double): String {
        val formatted = NumberFormat.getNumberInstance(Locale.forLanguageTag("tr-TR")).format(amount)
        return "$formatted ₺"
    }
}
