# 🚀 Toptan B2B — Kotlin Multiplatform (Android & iOS) Toptan E-Ticaret Sistemi

**Toptan B2B**, toptancılar ile perakendeci işletmeler arasındaki sipariş, stok, cari hesap (açık hesap) ve iskonto süreçlerini dijitalleştiren **Kotlin Multiplatform (KMP)** tabanlı bir B2B e-ticaret ve sipariş yönetim platformudur.

Ortak iş mantığı (`:shared`) **Kotlin Multiplatform** ile tek merkezde yazılmış; **Android** tarafı **Jetpack Compose**, **iOS** tarafı ise **SwiftUI** ile yerel (native) performans ve modern pazaryeri deneyimiyle geliştirilmiştir.

---

## 🌟 Öne Çıkan Özellikler

### 🛒 Müşteri (Perakendeci) Modülü
* **Trendyol Tarzı Pazaryeri Deneyimi (iOS):** Üstte sabit arama çubuğu (*ürün, kategori veya toptancı ara*), kategori filtreleme hapları, kampanya/VIP limit bannerları, onaylı toptancı mağaza vitrinleri ve 2 sütunlu modern ürün kartları.
* **Canlı Sepet Sayacı & Sabit Onay Çubuğu:** Ürün kartları üzerinde doğrudan `- / +` sepet kontrolü, minimum sepet tutarı ilerleme çubuğu ve VIP iskonto düşülmüş anlık toplam hesaplama.
* **Atomik Sipariş ve Stok/Cari Kontrolü:** Sipariş onayında Firestore Transaction ile ürün stoğu ve müşteri cari limiti aynı anda kontrol edilip güncellenir.
* **Favorilerim Sekmesi:** Sık alınan ürünlere özel favori listesi ve tek dokunuşla favoriye ekleme/çıkarma.
* **Tekrarla (Re-order) & PDF Sipariş Fişi:** Geçmiş siparişleri güncel stok ve fiyatlarla tek dokunuşla sepete aktarma, görsel kargo zaman çizelgesi (Timeline) ve cihaz içi PDF sipariş fişi oluşturup paylaşma.
* **Dinamik VIP Cari Kart:** Kullanılabilir açık hesap limiti ve kullanım oranına göre otomatik hesaplanan Silver / Gold / Platinum üyelik kartı.

### 🏢 Toptancı (Yönetici) Modülü
* **Yönetim Dashboard'u:** Gerçek zamanlı teslim edilen ciro, bekleyen sipariş sayısı, Top 3 ürün ve Top 3 müşteri analizleri (`AnalyticsEngine`).
* **Katalog ve Toplu CSV İçe Aktarma:** Fotoğraf yükleme (otomatik boyutlandırma ve JPEG sıkıştırma ile Firebase Storage), aktif/pasif ürün yönetimi, fiyat/stok güncelleme ve CSV dosyasından toplu ürün ekleme (`CsvProductParser`).
* **Cari & Müşteri Yönetimi:** Müşterilere özel kredi limiti tanımlama, VIP iskonto (%) atama, nakit/havale tahsilatı kaydetme ve cari hareket geçmişini görüntüleme.
* **Sipariş Yönetimi & İade:** Sipariş durumunu (*Hazırlanıyor → Yola Çıktı → Teslim Edildi*) güncelleme ve tek dokunuşla sipariş iptalinde hem cari limiti hem de ürün stoklarını geri yükleme.

---

## 🧩 Proje Mimarisi (KMP)

```text
toptan/
├── shared/                     # Kotlin Multiplatform ortak modül (Android + iOS Shared.framework)
│   └── src/commonMain/         # SharedModels, CartEngine, AnalyticsEngine, CsvProductParser, VipTierCalculator, CurrencyFormatter
├── app/                        # Android uygulaması (Kotlin + Jetpack Compose + Material 3)
├── iosApp/                     # iOS uygulaması (SwiftUI + SPM Firebase SDK + Shared.framework)
│   ├── ToptanB2B.xcodeproj     # Xcode projesi (Compile Kotlin Framework build phase dahil)
│   └── ToptanB2B/              # Views (Auth, Customer, Wholesaler), ViewModels, Services, Theme
└── functions/                  # Firebase Cloud Functions (bildirim ve arka plan tetikleyicileri)
```

---

## 🛠 Kullanılan Teknolojiler

* **Ortak İş Mantığı:** Kotlin Multiplatform (`kotlin = 2.2.10`), `Shared.framework` (iOS `arm64` / Simulator)
* **Android UI:** Jetpack Compose, Material Design 3, Coroutines & StateFlow, Coil
* **iOS UI:** SwiftUI (iOS 17+), `PhotosPicker`, `UIGraphicsPDFRenderer`, Swift Concurrency (`async/await`)
* **Backend & Bulut:** Firebase Authentication, Cloud Firestore (Transaction & Snapshot Listeners), Firebase Storage, Firebase Cloud Messaging, Cloud Functions

---

## ⚙️ Kurulum ve Çalıştırma

### 1. Depoyu Klonlayın
```bash
git clone https://github.com/KULLANICI_ADINIZ/toptan.git
cd toptan
```

### 2. Firebase Yapılandırması
* **Android:** Firebase Console'dan `google-services.json` dosyasını indirip `app/google-services.json` konumuna ekleyin.
* **iOS:** Firebase Console'dan `com.example.toptan.ios` Bundle ID için `GoogleService-Info.plist` dosyasını indirip `iosApp/ToptanB2B/GoogleService-Info.plist` konumuna ekleyin.

### 3. Android Uygulamasını Çalıştırma
Android Studio ile projeyi açıp **`:app`** konfigürasyonunu çalıştırabilir veya terminalden test edebilirsiniz:
```bash
./gradlew :shared:test :app:assembleDebug
```

### 4. iOS Uygulamasını Çalıştırma (macOS + Xcode)
1. `iosApp/ToptanB2B.xcodeproj` dosyasını **Xcode** ile açın.
2. Xcode'un Swift Package Manager üzerinden `firebase-ios-sdk` paketlerini (`FirebaseAuth`, `FirebaseCore`, `FirebaseFirestore`, `FirebaseStorage`) indirmesini bekleyin.
3. **Signing & Capabilities** sekmesinden kendi Apple Development Team hesabınızı seçin.
4. **▶ (Run)** tuşuna basın — Xcode derleme sırasında `:shared:embedAndSignAppleFrameworkForXcode` adımını otomatik çalıştırarak Kotlin KMP framework'ünü derleyip iPhone veya Simülatöre kuracaktır.
