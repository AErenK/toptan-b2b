package com.example.toptan.shared.model

enum class UserRole(val raw: String) {
    TOPTANCI("toptanci"),
    MUSTERI("musteri");

    companion object {
        fun fromRaw(raw: String?): UserRole {
            return if (raw?.lowercase() == TOPTANCI.raw) TOPTANCI else MUSTERI
        }
    }
}

enum class SubRole(val raw: String, val displayName: String) {
    PATRON("patron", "Patron"),
    MUHASEBE("muhasebe", "Muhasebe"),
    DEPOCU("depocu", "Depocu");

    val canManageOrders: Boolean get() = this == PATRON || this == DEPOCU
    val canManageCustomers: Boolean get() = this == PATRON || this == MUHASEBE
    val canViewRevenue: Boolean get() = this == PATRON || this == MUHASEBE
    val canAddProducts: Boolean get() = this == PATRON
    val canEditSettings: Boolean get() = this == PATRON
    val canManageCatalog: Boolean get() = true

    companion object {
        fun fromRaw(raw: String?): SubRole {
            return entries.firstOrNull { it.raw.equals(raw?.trim(), ignoreCase = true) } ?: PATRON
        }
    }
}

enum class OrderStatus(val raw: String) {
    PREPARING("Hazırlanıyor"),
    SHIPPED("Yola Çıktı"),
    DELIVERED("Teslim Edildi"),
    CANCELLED("İptal Edildi");

    val isActivePending: Boolean
        get() = this == PREPARING || this == SHIPPED

    val isCancelled: Boolean
        get() = this == CANCELLED

    companion object {
        fun fromRaw(raw: String?): OrderStatus {
            val normalized = raw?.trim()?.lowercase() ?: return PREPARING
            return when {
                normalized == "hazırlanıyor" || normalized == "hazirlaniyor" -> PREPARING
                normalized == "yola çıktı" || normalized == "yola cikti" || normalized == "kargoya verildi" -> SHIPPED
                normalized == "teslim edildi" -> DELIVERED
                normalized == "iptal edildi" -> CANCELLED
                else -> PREPARING
            }
        }
    }
}

enum class VipTier(val title: String) {
    SILVER("SILVER"),
    GOLD("GOLD"),
    PLATINUM("PLATINUM")
}

data class VipSummary(
    val tier: VipTier,
    val maxLimit: Double,
    val availableLimit: Double,
    val usedLimit: Double,
    val usagePercentage: Int
)

data class SharedToptanci(
    val id: String = "",
    val ad: String = "",
    val kategori: String = "Genel Toptan",
    val minSiparisTutari: Double = 0.0,
    val ayniGunKargo: Boolean = true,
    val onayliMi: Boolean = true
)

data class SharedUrun(
    val id: String = "",
    val toptanciId: String = "",
    val ad: String = "",
    val fiyat: Double = 0.0,
    val minAlimMiktari: Int = 1,
    val stok: Int = 0,
    val kategori: String = "",
    val gorselUrl: String = "",
    val eklenmeTarihi: Long = 0L,
    val aktifMi: Boolean = true
)

data class SharedSepetOgesi(
    val urun: SharedUrun,
    val secilenMiktar: Int
)

data class SharedSiparisKalemi(
    val urunId: String = "",
    val urunAdi: String = "",
    val adet: Int = 0,
    val birimFiyat: Double = 0.0
)

data class SharedSiparis(
    val siparisId: String = "",
    val musteriUid: String = "",
    val musteriEmail: String = "",
    val sirketUnvani: String = "",
    val teslimatAdresi: String = "",
    val vergiNo: String = "",
    val vergiDairesi: String = "",
    val yetkiliKisi: String = "",
    val telefon: String = "",
    val toptanciId: String = "",
    val siparisOzeti: String = "",
    val kalemler: List<SharedSiparisKalemi> = emptyList(),
    val toplamTutar: Double = 0.0,
    val uygulananIskonto: Double = 0.0,
    val durum: String = OrderStatus.PREPARING.raw,
    val tarih: Long = 0L
) {
    val status: OrderStatus get() = OrderStatus.fromRaw(durum)
}

data class SharedMusteri(
    val uid: String = "",
    val sirketUnvani: String = "",
    val yetkiliKisi: String = "",
    val telefon: String = "",
    val email: String = "",
    val vergiNo: String = "",
    val vergiDairesi: String = "",
    val cariLimit: Double = 50000.0,
    val maxCariLimit: Double = 50000.0,
    val iskontoOrani: Double = 0.0
)

data class SharedCariHareket(
    val islemId: String = "",
    val musteriUid: String = "",
    val toptanciId: String = "",
    val islemTuru: String = "",
    val tutar: Double = 0.0,
    val aciklama: String = "",
    val tarih: Long = 0L
)
