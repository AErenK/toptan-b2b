package com.example.toptan.shared.domain

import com.example.toptan.shared.model.SharedUrun

data class CsvParseResult(
    val products: List<SharedUrun>,
    val skippedRows: Int
)

object CsvProductParser {

    fun parse(lines: List<String>, toptanciId: String, timestamp: Long): CsvParseResult {
        val products = mutableListOf<SharedUrun>()
        var skipped = 0

        for (rawLine in lines) {
            val line = rawLine.trim().removePrefix("\uFEFF")
            if (line.isBlank()) continue
            if (line.contains("Ad,Fiyat", ignoreCase = true) || line.contains("Ad;Fiyat", ignoreCase = true)) {
                continue
            }

            val columns = splitCsvLine(line)
            if (columns.size < 5) {
                skipped++
                continue
            }

            val name = columns[0].trim()
            val price = columns[1].trim().replace(",", ".").toDoubleOrNull()
            val minQty = columns[2].trim().toIntOrNull() ?: 1
            val stock = columns[3].trim().toIntOrNull() ?: 0
            val category = columns[4].trim()
            val imageUrl = if (columns.size >= 6) columns[5].trim() else ""

            if (name.isBlank() || price == null || price < 0.0) {
                skipped++
                continue
            }

            products.add(
                SharedUrun(
                    toptanciId = toptanciId,
                    ad = name,
                    fiyat = price,
                    minAlimMiktari = minQty.coerceAtLeast(1),
                    stok = stock.coerceAtLeast(0),
                    kategori = category,
                    gorselUrl = imageUrl,
                    eklenmeTarihi = timestamp,
                    aktifMi = true
                )
            )
        }

        return CsvParseResult(products = products, skippedRows = skipped)
    }

    private fun splitCsvLine(line: String): List<String> {
        val result = mutableListOf<String>()
        val current = StringBuilder()
        var inQuotes = false

        for (ch in line) {
            when {
                ch == '"' -> inQuotes = !inQuotes
                (ch == ',' || ch == ';') && !inQuotes -> {
                    result.add(current.toString())
                    current.clear()
                }
                else -> current.append(ch)
            }
        }
        result.add(current.toString())
        return result
    }
}
