package com.example.toptan.viewmodel.toptanci

import android.net.Uri
import androidx.lifecycle.ViewModel
import com.example.toptan.model.Siparis
import com.example.toptan.model.Urun
import com.example.toptan.shared.domain.AnalyticsEngine
import com.example.toptan.shared.domain.CsvProductParser
import com.example.toptan.shared.model.OrderStatus
import com.example.toptan.shared.model.SharedSiparis
import com.example.toptan.shared.model.SharedSiparisKalemi
import com.google.firebase.auth.FirebaseAuth
import com.google.firebase.firestore.FieldValue
import com.google.firebase.firestore.FirebaseFirestore
import com.google.firebase.firestore.SetOptions
import com.google.firebase.messaging.FirebaseMessaging
import com.google.firebase.storage.FirebaseStorage
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import java.util.UUID

class ToptanciViewModel : ViewModel() {

    private val firestore = FirebaseFirestore.getInstance()
    private val auth = FirebaseAuth.getInstance()
    private val storage = FirebaseStorage.getInstance()

    private val _mesaj = MutableStateFlow<String?>(null)
    val mesaj: StateFlow<String?> = _mesaj.asStateFlow()

    private val _yukleniyor = MutableStateFlow(false)
    val yukleniyor: StateFlow<Boolean> = _yukleniyor.asStateFlow()

    private val _toplamUrunSayisi = MutableStateFlow(0)
    val toplamUrunSayisi: StateFlow<Int> = _toplamUrunSayisi

    private val _bekleyenSiparisSayisi = MutableStateFlow(0)
    val bekleyenSiparisSayisi: StateFlow<Int> = _bekleyenSiparisSayisi

    private val _toplamCiro = MutableStateFlow(0.0)
    val toplamCiro: StateFlow<Double> = _toplamCiro

    private val _toptanciUrunleri = MutableStateFlow<List<Urun>>(emptyList())
    val toptanciUrunleri: StateFlow<List<Urun>> = _toptanciUrunleri
    private val _toptanciSiparisleri = MutableStateFlow<List<Siparis>>(emptyList())
    val toptanciSiparisleri: StateFlow<List<Siparis>> = _toptanciSiparisleri

    private val _siparislerYukleniyor = MutableStateFlow(true)
    val siparislerYukleniyor: StateFlow<Boolean> = _siparislerYukleniyor

    private val _minSiparisTutari = MutableStateFlow(0.0)
    val minSiparisTutari: StateFlow<Double> = _minSiparisTutari.asStateFlow()

    private val _enCokSatanUrunler = MutableStateFlow<List<Pair<String, Int>>>(emptyList())
    val enCokSatanUrunler: StateFlow<List<Pair<String, Int>>> = _enCokSatanUrunler.asStateFlow()

    private val _enIyiMusteriler = MutableStateFlow<List<Pair<String, Double>>>(emptyList())
    val enIyiMusteriler: StateFlow<List<Pair<String, Double>>> = _enIyiMusteriler.asStateFlow()

    init {
        fcmTokenKaydet()
        istatistikleriGetir()
        toptanciUrunleriniGetir()
        siparisleriGetir()
        toptanciAyarlariniGetir()
    }

    private fun fcmTokenKaydet() {
        val userId = auth.currentUser?.uid ?: return

        FirebaseMessaging.getInstance().token.addOnCompleteListener { task ->
            if (task.isSuccessful) {
                val token = task.result
                val data = hashMapOf("fcmToken" to token)
                firestore.collection("kullanicilar").document(userId)
                    .set(data, SetOptions.merge())
            }
        }
    }

    fun siparisleriGetir() {
        val toptanciId = auth.currentUser?.uid ?: return
        _siparislerYukleniyor.value = true

        firestore.collection("siparisler")
            .whereEqualTo("toptanciId", toptanciId)
            .addSnapshotListener { snapshot, _ ->
                if (snapshot != null) {
                    val liste = snapshot.documents.mapNotNull { doc ->
                        doc.toObject(Siparis::class.java)?.copy(siparisId = doc.id)
                    }
                    _toptanciSiparisleri.value = liste.sortedByDescending { it.tarih }
                    analizleriHesapla(liste)
                    _siparislerYukleniyor.value = false
                }
            }
    }

    fun siparisDurumuGuncelle(siparisId: String, yeniDurum: String) {
        firestore.collection("siparisler").document(siparisId)
            .update("durum", yeniDurum)
    }

    fun siparisIptalEtVeIadeYap(siparis: Siparis) {
        val toptanciId = auth.currentUser?.uid ?: return
        if (OrderStatus.fromRaw(siparis.durum) == OrderStatus.CANCELLED) {
            _mesaj.value = "Bu sipariş zaten iptal edilmiş."
            return
        }

        val batch = firestore.batch()

        val siparisRef = firestore.collection("siparisler").document(siparis.siparisId)
        batch.update(siparisRef, "durum", OrderStatus.CANCELLED.raw)

        val musteriRef = firestore.collection("kullanicilar").document(siparis.musteriUid)
        batch.update(musteriRef, "cariLimit", FieldValue.increment(siparis.toplamTutar))

        // Stok iadesi: kalemler varsa doğrudan ID ile, yoksa özet üzerinden ürün adına göre eşleştir
        val kalemler = if (siparis.kalemler.isNotEmpty()) {
            siparis.kalemler
        } else {
            AnalyticsEngine.parseSummaryPairs(siparis.siparisOzeti).mapNotNull { (ad, adet) ->
                val eslesen = _toptanciUrunleri.value.firstOrNull {
                    it.ad.equals(ad, ignoreCase = true) && it.toptanciId == toptanciId
                }
                eslesen?.let {
                    com.example.toptan.model.SiparisKalemi(urunId = it.id, urunAdi = it.ad, adet = adet)
                }
            }
        }

        for (kalem in kalemler) {
            if (kalem.urunId.isNotBlank() && kalem.adet > 0) {
                val urunRef = firestore.collection("urunler").document(kalem.urunId)
                batch.update(urunRef, "stok", FieldValue.increment(kalem.adet.toLong()))
            }
        }

        batch.commit()
            .addOnSuccessListener {
                _mesaj.value = "Sipariş iptal edildi; ${siparis.toplamTutar} ₺ ve ürün stokları iade edildi."
            }
            .addOnFailureListener { hata ->
                _mesaj.value = "İptal işlemi başarısız: ${hata.message}"
            }
    }

    fun istatistikleriGetir() {
        val toptanciId = auth.currentUser?.uid ?: return

        firestore.collection("urunler").whereEqualTo("toptanciId", toptanciId)
            .addSnapshotListener { snapshot, _ ->
                _toplamUrunSayisi.value = snapshot?.size() ?: 0
            }

        firestore.collection("siparisler").whereEqualTo("toptanciId", toptanciId)
            .addSnapshotListener { snapshot, _ ->
                if (snapshot != null) {
                    var bekleyen = 0
                    var ciro = 0.0
                    for (doc in snapshot.documents) {
                        val durum = OrderStatus.fromRaw(doc.getString("durum"))
                        val tutar = doc.getDouble("toplamTutar") ?: 0.0
                        when {
                            durum == OrderStatus.CANCELLED -> Unit
                            durum == OrderStatus.DELIVERED -> ciro += tutar
                            durum.isActivePending -> bekleyen++
                        }
                    }
                    _bekleyenSiparisSayisi.value = bekleyen
                    _toplamCiro.value = ciro
                }
            }
    }

    fun toptanciUrunleriniGetir() {
        val toptanciId = auth.currentUser?.uid ?: return

        firestore.collection("urunler")
            .whereEqualTo("toptanciId", toptanciId)
            .addSnapshotListener { snapshot, hata ->
                if (hata != null || snapshot == null) return@addSnapshotListener

                val urunListesi = snapshot.documents.mapNotNull { doc ->
                    doc.toObject(Urun::class.java)?.copy(id = doc.id)
                }
                _toptanciUrunleri.value = urunListesi
            }
    }

    fun urunSil(urunId: String) {
        firestore.collection("urunler").document(urunId).delete()
            .addOnSuccessListener {
                _mesaj.value = "Ürün başarıyla silindi."
            }
            .addOnFailureListener {
                _mesaj.value = "Silme işlemi başarısız oldu."
            }
    }

    fun urunGuncelle(urunId: String, yeniFiyat: Double, yeniStok: Int) {
        val guncelVeriler = mapOf(
            "fiyat" to yeniFiyat,
            "stok" to yeniStok
        )

        firestore.collection("urunler").document(urunId).update(guncelVeriler)
            .addOnSuccessListener {
                _mesaj.value = "Ürün bilgileri başarıyla güncellendi."
            }
            .addOnFailureListener {
                _mesaj.value = "Güncelleme başarısız oldu."
            }
    }

    fun urunAktiflikDegistir(urunId: String, aktifMi: Boolean) {
        firestore.collection("urunler").document(urunId).update("aktifMi", aktifMi)
            .addOnSuccessListener {
                val durum = if (aktifMi) "satışa açıldı" else "pasife alındı"
                _mesaj.value = "Ürün başarıyla $durum."
            }
    }

    fun urunEkle(urunAdi: String, fiyatStr: String, minAlimStr: String, stokStr: String, kategori: String, gorselUri: Uri?) {
        val fiyat = fiyatStr.toDoubleOrNull()
        val minAlim = minAlimStr.toIntOrNull()
        val stok = stokStr.toIntOrNull()

        if (urunAdi.isEmpty() || fiyat == null || minAlim == null || stok == null) {
            _mesaj.value = "Lütfen tüm alanları geçerli şekilde doldurun."
            return
        }

        val toptanciId = auth.currentUser?.uid
        if (toptanciId == null) {
            _mesaj.value = "Hata: Kullanıcı oturumu bulunamadı."
            return
        }

        _yukleniyor.value = true

        if (gorselUri != null) {
            _mesaj.value = "Fotoğraf yükleniyor, lütfen bekleyin..."
            val dosyaYolu = storage.reference.child("urun_gorselleri/${UUID.randomUUID()}.jpg")

            dosyaYolu.putFile(gorselUri)
                .addOnSuccessListener {
                    dosyaYolu.downloadUrl.addOnSuccessListener { uri ->
                        firestoreKaydet(toptanciId, urunAdi, fiyat, minAlim, stok, kategori, uri.toString())
                    }
                }
                .addOnFailureListener {
                    _yukleniyor.value = false
                    _mesaj.value = "Fotoğraf yüklenirken hata oluştu."
                }
        } else {
            firestoreKaydet(toptanciId, urunAdi, fiyat, minAlim, stok, kategori, "")
        }
    }

    private fun firestoreKaydet(toptanciId: String, ad: String, fiyat: Double, minAlim: Int, stok: Int, kategori: String, gorselUrl: String) {
        val yeniUrunRef = firestore.collection("urunler").document()
        val urun = hashMapOf(
            "id" to yeniUrunRef.id,
            "toptanciId" to toptanciId,
            "ad" to ad,
            "fiyat" to fiyat,
            "minAlimMiktari" to minAlim,
            "stok" to stok,
            "kategori" to kategori,
            "gorselUrl" to gorselUrl,
            "eklenmeTarihi" to System.currentTimeMillis(),
            "aktifMi" to true
        )

        yeniUrunRef.set(urun)
            .addOnSuccessListener {
                _yukleniyor.value = false
                _mesaj.value = "Ürün başarıyla eklendi!"
            }
            .addOnFailureListener { hata ->
                _yukleniyor.value = false
                _mesaj.value = "Ürün eklenirken bir hata oluştu: ${hata.message}"
            }
    }

    fun toptanciAyarlariniGetir() {
        val uid = auth.currentUser?.uid ?: return
        firestore.collection("kullanicilar").document(uid).addSnapshotListener { snap, _ ->
            if (snap != null && snap.exists()) {
                _minSiparisTutari.value = snap.getDouble("minSiparisTutari") ?: 0.0
            }
        }
    }

    fun minSiparisTutariniGuncelle(yeniTutar: Double) {
        val uid = auth.currentUser?.uid ?: return
        firestore.collection("kullanicilar").document(uid).update("minSiparisTutari", yeniTutar)
            .addOnSuccessListener { _mesaj.value = "Minimum sipariş tutarı güncellendi." }
    }

    fun analizleriHesapla(siparisler: List<Siparis>) {
        val sharedOrders = siparisler.map { s ->
            SharedSiparis(
                siparisId = s.siparisId,
                sirketUnvani = s.sirketUnvani,
                siparisOzeti = s.siparisOzeti,
                kalemler = s.kalemler.map {
                    SharedSiparisKalemi(it.urunId, it.urunAdi, it.adet, it.birimFiyat)
                },
                toplamTutar = s.toplamTutar,
                durum = s.durum,
                tarih = s.tarih
            )
        }
        val stats = AnalyticsEngine.calculateDashboardStats(sharedOrders)
        _enCokSatanUrunler.value = stats.topProducts.map { it.urunAdi to it.toplamAdet }
        _enIyiMusteriler.value = stats.topCustomers.map { it.sirketUnvani to it.toplamCiro }
    }

    fun topluUrunEkle(csvSatirlari: List<String>) {
        _yukleniyor.value = true
        val toptanciId = auth.currentUser?.uid ?: run {
            _yukleniyor.value = false
            return
        }

        val parsed = CsvProductParser.parse(csvSatirlari, toptanciId, System.currentTimeMillis())
        if (parsed.products.isEmpty()) {
            _yukleniyor.value = false
            _mesaj.value = "Dosya formatı hatalı. (Sütunlar: Ad,Fiyat,MinAlim,Stok,Kategori)"
            return
        }

        val batch = firestore.batch()
        for (urun in parsed.products) {
            val yeniUrunRef = firestore.collection("urunler").document()
            val urunMap = hashMapOf(
                "id" to yeniUrunRef.id,
                "toptanciId" to urun.toptanciId,
                "ad" to urun.ad,
                "fiyat" to urun.fiyat,
                "minAlimMiktari" to urun.minAlimMiktari,
                "stok" to urun.stok,
                "kategori" to urun.kategori,
                "gorselUrl" to urun.gorselUrl,
                "eklenmeTarihi" to urun.eklenmeTarihi,
                "aktifMi" to true
            )
            batch.set(yeniUrunRef, urunMap)
        }

        batch.commit()
            .addOnSuccessListener {
                _yukleniyor.value = false
                _mesaj.value = "${parsed.products.size} ürün sisteminize başarıyla işlendi! (başarılı)"
            }
            .addOnFailureListener {
                _yukleniyor.value = false
                _mesaj.value = "Toplu yükleme başarısız: ${it.message}"
            }
    }

    fun mesajiTemizle() {
        _mesaj.value = null
    }
}
