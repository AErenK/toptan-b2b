package com.example.toptan.viewmodel.musteri

import androidx.lifecycle.ViewModel
import com.example.toptan.model.Urun
import com.example.toptan.shared.domain.CartEngine
import com.example.toptan.shared.model.OrderStatus
import com.example.toptan.shared.model.SharedSepetOgesi
import com.example.toptan.shared.model.SharedUrun
import com.google.firebase.auth.FirebaseAuth
import com.google.firebase.firestore.FirebaseFirestore
import com.google.firebase.firestore.FirebaseFirestoreException
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow

data class SepetOgesi(val urun: Urun, var secilenMiktar: Int)

class CartViewModel : ViewModel() {
    private val firestore = FirebaseFirestore.getInstance()
    private val auth = FirebaseAuth.getInstance()

    private val _sepet = MutableStateFlow<List<SepetOgesi>>(emptyList())
    val sepet: StateFlow<List<SepetOgesi>> = _sepet

    private val _toplamTutar = MutableStateFlow(0.0)
    val toplamTutar: StateFlow<Double> = _toplamTutar

    private val _siparisMesaji = MutableStateFlow<String?>(null)
    val siparisMesaji: StateFlow<String?> = _siparisMesaji

    private val _siparisBasarili = MutableStateFlow(false)
    val siparisBasarili: StateFlow<Boolean> = _siparisBasarili.asStateFlow()

    private val _iskontoOrani = MutableStateFlow(0.0)
    val iskontoOrani: StateFlow<Double> = _iskontoOrani.asStateFlow()

    private val _toptanciMinLimit = MutableStateFlow(0.0)
    val toptanciMinLimit: StateFlow<Double> = _toptanciMinLimit.asStateFlow()

    init {
        kullaniciBilgileriniDinle()
    }

    private fun Urun.toShared(): SharedUrun = SharedUrun(
        id = id,
        toptanciId = toptanciId,
        ad = ad,
        fiyat = fiyat,
        minAlimMiktari = minAlimMiktari,
        stok = stok,
        kategori = kategori,
        gorselUrl = gorselUrl,
        eklenmeTarihi = eklenmeTarihi,
        aktifMi = aktifMi
    )

    private fun SharedUrun.toApp(): Urun = Urun(
        id = id,
        toptanciId = toptanciId,
        ad = ad,
        fiyat = fiyat,
        minAlimMiktari = minAlimMiktari,
        stok = stok,
        kategori = kategori,
        gorselUrl = gorselUrl,
        eklenmeTarihi = eklenmeTarihi,
        aktifMi = aktifMi
    )

    private fun List<SepetOgesi>.toShared(): List<SharedSepetOgesi> =
        map { SharedSepetOgesi(it.urun.toShared(), it.secilenMiktar) }

    private fun List<SharedSepetOgesi>.toApp(): List<SepetOgesi> =
        map { SepetOgesi(it.urun.toApp(), it.secilenMiktar) }

    private fun kullaniciBilgileriniDinle() {
        val uid = auth.currentUser?.uid ?: return
        firestore.collection("kullanicilar").document(uid).addSnapshotListener { snap, _ ->
            if (snap != null && snap.exists()) {
                _iskontoOrani.value = snap.getDouble("iskontoOrani") ?: 0.0
                hesaplaToplamTutar()
            }
        }
    }

    private fun toptanciKuraliniGetir(toptanciId: String) {
        firestore.collection("kullanicilar").document(toptanciId).get().addOnSuccessListener { snap ->
            if (snap.exists()) {
                _toptanciMinLimit.value = snap.getDouble("minSiparisTutari") ?: 0.0
            }
        }
    }

    fun sepeteEkle(urun: Urun) {
        val wasEmpty = _sepet.value.isEmpty()
        val result = CartEngine.addItem(_sepet.value.toShared(), urun.toShared(), _iskontoOrani.value)
        if (result.isError) {
            _siparisMesaji.value = result.message
            return
        }
        if (wasEmpty) {
            toptanciKuraliniGetir(urun.toptanciId)
        }
        _sepet.value = result.items.toApp()
        _toplamTutar.value = result.totalAmount
    }

    fun miktarArtir(urunId: String) {
        val result = CartEngine.incrementItem(_sepet.value.toShared(), urunId, _iskontoOrani.value)
        if (result.isError) {
            _siparisMesaji.value = result.message
        }
        _sepet.value = result.items.toApp()
        _toplamTutar.value = result.totalAmount
    }

    fun miktarAzalt(urunId: String) {
        val result = CartEngine.decrementItem(_sepet.value.toShared(), urunId, _iskontoOrani.value)
        _sepet.value = result.items.toApp()
        _toplamTutar.value = result.totalAmount
    }

    private fun hesaplaToplamTutar() {
        _toplamTutar.value = CartEngine.calculateTotal(_sepet.value.toShared(), _iskontoOrani.value)
    }

    fun siparisiTamamla(toplamTutar: Double, sepetOzet: String) {
        val aktifKullanici = auth.currentUser
        if (aktifKullanici == null) {
            _siparisMesaji.value = "Hata: Oturum açmadan sipariş veremezsiniz."
            return
        }

        val currentItems = _sepet.value
        val toptanciId = currentItems.firstOrNull()?.urun?.toptanciId
        if (toptanciId == null) {
            _siparisMesaji.value = "Hata: Sipariş verilecek toptancı bulunamadı."
            return
        }

        val limit = _toptanciMinLimit.value
        if (toplamTutar < limit) {
            _siparisMesaji.value = "Hata: Bu toptancının minimum sipariş limiti $limit ₺'dir."
            return
        }

        _siparisMesaji.value = "Stok ve cari limitiniz kontrol ediliyor..."
        val kullaniciRef = firestore.collection("kullanicilar").document(aktifKullanici.uid)
        val siparisRef = firestore.collection("siparisler").document()
        val iskonto = _iskontoOrani.value
        val kalemMaps = CartEngine.buildOrderItems(currentItems.toShared(), iskonto).map {
            hashMapOf(
                "urunId" to it.urunId,
                "urunAdi" to it.urunAdi,
                "adet" to it.adet,
                "birimFiyat" to it.birimFiyat
            )
        }

        // Atomik Transaction: hem cari limit hem de tüm ürün stokları eşzamanlı olarak doğrulanıp düşülür
        firestore.runTransaction { transaction ->
            val userSnap = transaction.get(kullaniciRef)
            val mevcutLimit = if (userSnap.exists() && userSnap.contains("cariLimit")) {
                userSnap.getDouble("cariLimit") ?: 50000.0
            } else {
                50000.0
            }

            if (toplamTutar > mevcutLimit) {
                throw FirebaseFirestoreException(
                    "Cari limitiniz yetersiz! (Kalan Limit: $mevcutLimit ₺)",
                    FirebaseFirestoreException.Code.ABORTED
                )
            }

            val urunSnapshots = currentItems.map { oge ->
                val urunRef = firestore.collection("urunler").document(oge.urun.id)
                Triple(oge, urunRef, transaction.get(urunRef))
            }

            for ((oge, urunRef, urunSnap) in urunSnapshots) {
                val guncelStok = urunSnap.getLong("stok") ?: 0L
                if (guncelStok < oge.secilenMiktar) {
                    throw FirebaseFirestoreException(
                        "${oge.urun.ad} için yeterli stok kalmadı (Mevcut: $guncelStok).",
                        FirebaseFirestoreException.Code.ABORTED
                    )
                }
                transaction.update(urunRef, "stok", guncelStok - oge.secilenMiktar)
            }

            transaction.update(kullaniciRef, "cariLimit", mevcutLimit - toplamTutar)

            val yeniSiparis = hashMapOf(
                "siparisId" to siparisRef.id,
                "musteriUid" to aktifKullanici.uid,
                "musteriEmail" to (aktifKullanici.email ?: "Bilinmiyor"),
                "sirketUnvani" to (userSnap.getString("sirketUnvani") ?: "Belirtilmemiş Şirket"),
                "teslimatAdresi" to (userSnap.getString("adres") ?: "Adres Belirtilmemiş"),
                "vergiNo" to (userSnap.getString("vergiNo") ?: "-"),
                "vergiDairesi" to (userSnap.getString("vergiDairesi") ?: "-"),
                "yetkiliKisi" to (userSnap.getString("yetkiliKisi") ?: "Belirtilmemiş"),
                "telefon" to (userSnap.getString("telefon") ?: "Belirtilmemiş"),
                "toptanciId" to toptanciId,
                "siparisOzeti" to sepetOzet,
                "kalemler" to kalemMaps,
                "toplamTutar" to toplamTutar,
                "uygulananIskonto" to iskonto,
                "durum" to OrderStatus.PREPARING.raw,
                "tarih" to System.currentTimeMillis()
            )
            transaction.set(siparisRef, yeniSiparis)
            null
        }.addOnSuccessListener {
            _siparisBasarili.value = true
            _siparisMesaji.value = "Siparişiniz Açık Hesabınıza (Cari) işlenerek onaylandı."
            sepetiTemizle()
        }.addOnFailureListener { hata ->
            _siparisMesaji.value = "Hata: ${hata.message}"
        }
    }

    fun gecmisSiparisiTekrarla(siparisOzeti: String, toptanciId: String, onSuccess: () -> Unit) {
        _siparisMesaji.value = "Ürünlerin güncel durumları kontrol ediliyor..."
        firestore.collection("urunler")
            .whereEqualTo("toptanciId", toptanciId)
            .whereEqualTo("aktifMi", true)
            .get()
            .addOnSuccessListener { snapshot ->
                val guncelUrunler = snapshot.documents.mapNotNull {
                    it.toObject(Urun::class.java)?.copy(id = it.id)?.toShared()
                }
                val result = CartEngine.reorderFromHistory(
                    structuredItems = emptyList(),
                    legacySummary = siparisOzeti,
                    catalogProducts = guncelUrunler,
                    discountRate = _iskontoOrani.value
                )
                if (!result.isError && result.items.isNotEmpty()) {
                    _sepet.value = result.items.toApp()
                    _toplamTutar.value = result.totalAmount
                    toptanciKuraliniGetir(toptanciId)
                    _siparisMesaji.value = result.message
                    onSuccess()
                } else {
                    _siparisMesaji.value = result.message
                }
            }
            .addOnFailureListener { _siparisMesaji.value = "Katalog kontrol edilirken hata oluştu." }
    }

    fun mesajiTemizle() { _siparisMesaji.value = null }
    fun sepetiTemizle() { _sepet.value = emptyList(); _toptanciMinLimit.value = 0.0; hesaplaToplamTutar() }
    fun urunuSil(silinecekUrunId: String) {
        val result = CartEngine.removeItem(_sepet.value.toShared(), silinecekUrunId, _iskontoOrani.value)
        _sepet.value = result.items.toApp()
        if (_sepet.value.isEmpty()) _toptanciMinLimit.value = 0.0
        _toplamTutar.value = result.totalAmount
    }
    fun siparisBasariliDurumunuSifirla() { _siparisBasarili.value = false }
}
