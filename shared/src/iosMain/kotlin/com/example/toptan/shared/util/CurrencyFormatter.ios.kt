package com.example.toptan.shared.util

import platform.Foundation.NSNumber
import platform.Foundation.NSNumberFormatter
import platform.Foundation.NSNumberFormatterDecimalStyle
import platform.Foundation.NSLocale

actual object CurrencyFormatter {
    actual fun formatTRY(amount: Double): String {
        val formatter = NSNumberFormatter()
        formatter.numberStyle = NSNumberFormatterDecimalStyle
        formatter.locale = NSLocale(localeIdentifier = "tr_TR")
        formatter.maximumFractionDigits = 2u
        val formatted = formatter.stringFromNumber(NSNumber(double = amount)) ?: amount.toString()
        return "$formatted ₺"
    }
}
