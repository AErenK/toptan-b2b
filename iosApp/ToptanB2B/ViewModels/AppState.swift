import Foundation
import SwiftUI
import Shared
#if canImport(FirebaseFirestore)
import FirebaseFirestore
#endif

@MainActor
final class AppState: ObservableObject {
    enum Route {
        case splash
        case login
        case customerHome
        case wholesalerHome
    }

    @Published var route: Route = .splash
    @Published var userRole: UserRole = .musteri
    @Published var subRole: SubRole = .patron
    @Published var userEmail: String = ""
    @Published var alertMessage: String?
    @Published var toastMessage: String?

    // Customer State
    @Published var wholesalers: [SharedToptanci] = []
    @Published var allActiveProducts: [SharedUrun] = []
    @Published var newProducts: [SharedUrun] = []
    @Published var catalogProducts: [SharedUrun] = []
    @Published var favoriteProductIds: Set<String> = []
    @Published var cartItems: [SharedSepetOgesi] = []
    @Published var cartTotal: Double = 0.0
    @Published var wholesalerMinLimit: Double = 0.0
    @Published var discountRate: Double = 0.0
    @Published var customerOrders: [SharedSiparis] = []
    @Published var customerProfile: SharedMusteri = SharedMusteri(
        uid: "", sirketUnvani: "Yükleniyor...", yetkiliKisi: "-", telefon: "-", email: "-",
        vergiNo: "-", vergiDairesi: "-", cariLimit: 50000, maxCariLimit: 50000, iskontoOrani: 0
    )
    @Published var customerAddress: String = "-"

    // Wholesaler State
    @Published var wholesalerProducts: [SharedUrun] = []
    @Published var wholesalerOrders: [SharedSiparis] = []
    @Published var wholesalerCustomers: [SharedMusteri] = []
    @Published var customerMovements: [SharedCariHareket] = []
    @Published var wholesalerMinOrderSetting: Double = 0.0
    @Published var dashboardStats: DashboardStats = DashboardStats(totalRevenue: 0, pendingOrderCount: 0, topProducts: [], topCustomers: [])

    private var toastTask: Task<Void, Never>?

    #if canImport(FirebaseFirestore)
    private var listeners: [ListenerRegistration] = []
    #endif

    func showToast(_ message: String?) {
        guard let message, !message.isEmpty else { return }
        toastTask?.cancel()
        withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) {
            toastMessage = message
        }
        toastTask = Task {
            try? await Task.sleep(nanoseconds: 2_000_000_000)
            guard !Task.isCancelled else { return }
            withAnimation(.easeOut(duration: 0.25)) {
                toastMessage = nil
            }
        }
    }

    func wholesalerName(for id: String) -> String {
        wholesalers.first(where: { $0.id == id })?.ad ?? "Toptancı Mağaza"
    }

    func cartQuantity(for productId: String) -> Int32 {
        cartItems.first(where: { $0.urun.id == productId })?.secilenMiktar ?? 0
    }

    func discountedPrice(for price: Double) -> Double {
        guard discountRate > 0 else { return price }
        return price * (1.0 - (discountRate / 100.0))
    }

    func checkSessionOnLaunch() async {
        try? await Task.sleep(nanoseconds: 1_500_000_000)
        do {
            if let session = try await FirebaseService.shared.fetchCurrentUserRole() {
                userRole = session.rol
                subRole = session.altRol
                userEmail = FirebaseService.shared.currentUserEmail ?? ""
                startListeners()
                route = (session.rol == .toptanci) ? .wholesalerHome : .customerHome
            } else {
                route = .login
            }
        } catch {
            route = .login
        }
    }

    func signIn(email: String, password: String) async {
        do {
            let res = try await FirebaseService.shared.signIn(email: email, password: password)
            userRole = res.rol
            subRole = res.altRol
            userEmail = email
            startListeners()
            route = (res.rol == .toptanci) ? .wholesalerHome : .customerHome
        } catch {
            alertMessage = error.localizedDescription
        }
    }

    func signUp(
        email: String, password: String, rol: UserRole,
        sirketUnvani: String, vergiDairesi: String, vergiNo: String,
        adres: String, yetkiliKisi: String, telefon: String
    ) async {
        do {
            _ = try await FirebaseService.shared.signUp(
                email: email, password: password, rol: rol,
                sirketUnvani: sirketUnvani, vergiDairesi: vergiDairesi,
                vergiNo: vergiNo, adres: adres, yetkiliKisi: yetkiliKisi, telefon: telefon
            )
            userRole = rol
            subRole = .patron
            userEmail = email
            startListeners()
            route = (rol == .toptanci) ? .wholesalerHome : .customerHome
        } catch {
            alertMessage = error.localizedDescription
        }
    }

    func signOut() {
        stopListeners()
        clearCart()
        FirebaseService.shared.signOut()
        route = .login
    }

    // MARK: - Cart Engine Integration (Shared KMP)
    func addToCart(_ product: SharedUrun) {
        let wasEmpty = cartItems.isEmpty
        let result = CartEngine.shared.addItem(currentItems: cartItems, product: product, discountRate: discountRate)
        if result.isError {
            alertMessage = result.message
            return
        }
        cartItems = result.items
        cartTotal = result.totalAmount
        if wasEmpty {
            fetchWholesalerMinLimit(product.toptanciId)
        }
        showToast(result.message)
    }

    func incrementCartItem(_ productId: String) {
        let result = CartEngine.shared.incrementItem(currentItems: cartItems, productId: productId, discountRate: discountRate)
        if result.isError {
            alertMessage = result.message
        }
        cartItems = result.items
        cartTotal = result.totalAmount
    }

    func decrementCartItem(_ productId: String) {
        let result = CartEngine.shared.decrementItem(currentItems: cartItems, productId: productId, discountRate: discountRate)
        cartItems = result.items
        cartTotal = result.totalAmount
        if cartItems.isEmpty { wholesalerMinLimit = 0.0 }
    }

    func removeFromCart(_ productId: String) {
        let result = CartEngine.shared.removeItem(currentItems: cartItems, productId: productId, discountRate: discountRate)
        cartItems = result.items
        cartTotal = result.totalAmount
        if cartItems.isEmpty { wholesalerMinLimit = 0.0 }
    }

    func clearCart() {
        cartItems = []
        cartTotal = 0.0
        wholesalerMinLimit = 0.0
    }

    func checkout() async {
        guard let wholesalerId = cartItems.first?.urun.toptanciId else { return }
        let validation = CartEngine.shared.validateCheckout(
            items: cartItems,
            minOrderAmount: wholesalerMinLimit,
            availableCreditLimit: customerProfile.cariLimit,
            discountRate: discountRate
        )
        if !validation.isValid {
            alertMessage = validation.errorMessage
            return
        }
        do {
            try await FirebaseService.shared.placeOrderTransaction(
                items: cartItems,
                totalAmount: cartTotal,
                discountRate: discountRate,
                wholesalerId: wholesalerId
            )
            clearCart()
            alertMessage = "Siparişiniz Açık Hesabınıza (Cari) işlenerek onaylandı."
        } catch {
            alertMessage = error.localizedDescription
        }
    }

    func reorder(_ order: SharedSiparis) async -> Bool {
        #if canImport(FirebaseFirestore)
        do {
            let snap = try await Firestore.firestore().collection("urunler")
                .whereField("toptanciId", isEqualTo: order.toptanciId)
                .whereField("aktifMi", isEqualTo: true)
                .getDocuments()
            let products = snap.documents.map { Self.mapProduct(doc: $0) }
            let result = CartEngine.shared.reorderFromHistory(
                structuredItems: order.kalemler,
                legacySummary: order.siparisOzeti,
                catalogProducts: products,
                discountRate: discountRate
            )
            if !result.isError && !result.items.isEmpty {
                cartItems = result.items
                cartTotal = result.totalAmount
                fetchWholesalerMinLimit(order.toptanciId)
                showToast(result.message)
                return true
            }
            alertMessage = result.message
            return false
        } catch {
            alertMessage = "Katalog kontrol edilirken hata oluştu."
            return false
        }
        #else
        return false
        #endif
    }

    // MARK: - Firestore Listeners & Mutations
    private func stopListeners() {
        #if canImport(FirebaseFirestore)
        listeners.forEach { $0.remove() }
        listeners.removeAll()
        #endif
    }

    private func startListeners() {
        stopListeners()
        #if canImport(FirebaseFirestore)
        guard let uid = FirebaseService.shared.currentUserId else { return }
        let db = Firestore.firestore()

        if userRole == .toptanci {
            let pListener = db.collection("urunler").whereField("toptanciId", isEqualTo: uid)
                .addSnapshotListener { [weak self] snap, _ in
                    guard let self, let docs = snap?.documents else { return }
                    self.wholesalerProducts = docs.map { Self.mapProduct(doc: $0) }
                        .sorted { $0.eklenmeTarihi > $1.eklenmeTarihi }
                }
            let oListener = db.collection("siparisler").whereField("toptanciId", isEqualTo: uid)
                .addSnapshotListener { [weak self] snap, _ in
                    guard let self, let docs = snap?.documents else { return }
                    let list = docs.map { Self.mapOrder(doc: $0) }.sorted { $0.tarih > $1.tarih }
                    self.wholesalerOrders = list
                    self.dashboardStats = AnalyticsEngine.shared.calculateDashboardStats(orders: list)
                }
            let uListener = db.collection("kullanicilar").document(uid)
                .addSnapshotListener { [weak self] snap, _ in
                    guard let self, let data = snap?.data() else { return }
                    self.wholesalerMinOrderSetting = (data["minSiparisTutari"] as? NSNumber)?.doubleValue ?? 0.0
                }
            listeners.append(contentsOf: [pListener, oListener, uListener])
            Task { await fetchWholesalerCustomers() }
        } else {
            let wListener = db.collection("kullanicilar").whereField("rol", isEqualTo: "toptanci")
                .addSnapshotListener { [weak self] snap, _ in
                    guard let self, let docs = snap?.documents else { return }
                    self.wholesalers = docs.map { doc in
                        let data = doc.data()
                        return SharedToptanci(
                            id: doc.documentID,
                            ad: (data["sirketUnvani"] as? String) ?? "Belirtilmemiş Şirket",
                            kategori: "Genel Toptan",
                            minSiparisTutari: (data["minSiparisTutari"] as? NSNumber)?.doubleValue ?? 0.0,
                            ayniGunKargo: true,
                            onayliMi: true
                        )
                    }
                }
            // Composite index gerektirmeden tüm aktif ürünleri dinleyip istemci tarafında sıralıyoruz
            let nListener = db.collection("urunler").whereField("aktifMi", isEqualTo: true)
                .addSnapshotListener { [weak self] snap, _ in
                    guard let self, let docs = snap?.documents else { return }
                    let sorted = docs.map { Self.mapProduct(doc: $0) }
                        .sorted { $0.eklenmeTarihi > $1.eklenmeTarihi }
                    self.allActiveProducts = sorted
                    self.newProducts = Array(sorted.prefix(10))
                }
            let oListener = db.collection("siparisler").whereField("musteriUid", isEqualTo: uid)
                .addSnapshotListener { [weak self] snap, _ in
                    guard let self, let docs = snap?.documents else { return }
                    self.customerOrders = docs.map { Self.mapOrder(doc: $0) }.sorted { $0.tarih > $1.tarih }
                }
            let pListener = db.collection("kullanicilar").document(uid)
                .addSnapshotListener { [weak self] snap, _ in
                    guard let self, let data = snap?.data() else { return }
                    let favs = (data["favoriUrunler"] as? [String]) ?? []
                    self.favoriteProductIds = Set(favs)
                    let discount = (data["iskontoOrani"] as? NSNumber)?.doubleValue ?? 0.0
                    self.discountRate = discount
                    self.cartTotal = CartEngine.shared.calculateTotal(items: self.cartItems, discountRate: discount)
                    let limit = (data["cariLimit"] as? NSNumber)?.doubleValue ?? 50000.0
                    let maxLim = (data["maxCariLimit"] as? NSNumber)?.doubleValue ?? max(50000.0, limit)
                    self.customerAddress = (data["adres"] as? String) ?? "-"
                    self.customerProfile = SharedMusteri(
                        uid: uid,
                        sirketUnvani: (data["sirketUnvani"] as? String) ?? "Şirket Adı Belirtilmemiş",
                        yetkiliKisi: (data["yetkiliKisi"] as? String) ?? "-",
                        telefon: (data["telefon"] as? String) ?? "-",
                        email: (data["email"] as? String) ?? self.userEmail,
                        vergiNo: (data["vergiNo"] as? String) ?? "-",
                        vergiDairesi: (data["vergiDairesi"] as? String) ?? "-",
                        cariLimit: limit,
                        maxCariLimit: maxLim,
                        iskontoOrani: discount
                    )
                }
            listeners.append(contentsOf: [wListener, nListener, oListener, pListener])
        }
        #endif
    }

    func fetchCatalog(for wholesalerId: String) {
        #if canImport(FirebaseFirestore)
        Task {
            guard let snap = try? await Firestore.firestore().collection("urunler")
                .whereField("toptanciId", isEqualTo: wholesalerId)
                .whereField("aktifMi", isEqualTo: true)
                .getDocuments() else { return }
            self.catalogProducts = snap.documents.map { Self.mapProduct(doc: $0) }
                .sorted { $0.eklenmeTarihi > $1.eklenmeTarihi }
        }
        #endif
    }

    func toggleFavorite(_ productId: String) {
        #if canImport(FirebaseFirestore)
        guard let uid = FirebaseService.shared.currentUserId else { return }
        let ref = Firestore.firestore().collection("kullanicilar").document(uid)
        if favoriteProductIds.contains(productId) {
            favoriteProductIds.remove(productId)
            ref.updateData(["favoriUrunler": FieldValue.arrayRemove([productId])])
            showToast("Favorilerden çıkarıldı")
        } else {
            favoriteProductIds.insert(productId)
            ref.updateData(["favoriUrunler": FieldValue.arrayUnion([productId])])
            showToast("Favorilere eklendi")
        }
        #endif
    }

    func updateCustomerProfile(sirketUnvani: String, yetkiliKisi: String, telefon: String, vergiDairesi: String, vergiNo: String, adres: String) async {
        #if canImport(FirebaseFirestore)
        guard let uid = FirebaseService.shared.currentUserId else { return }
        do {
            try await Firestore.firestore().collection("kullanicilar").document(uid).updateData([
                "sirketUnvani": sirketUnvani.trimmingCharacters(in: .whitespacesAndNewlines),
                "yetkiliKisi": yetkiliKisi.trimmingCharacters(in: .whitespacesAndNewlines),
                "telefon": telefon.trimmingCharacters(in: .whitespacesAndNewlines),
                "vergiDairesi": vergiDairesi.trimmingCharacters(in: .whitespacesAndNewlines),
                "vergiNo": vergiNo.trimmingCharacters(in: .whitespacesAndNewlines),
                "adres": adres.trimmingCharacters(in: .whitespacesAndNewlines)
            ])
            showToast("Profiliniz güncellendi")
        } catch {
            alertMessage = error.localizedDescription
        }
        #endif
    }

    private func fetchWholesalerMinLimit(_ wholesalerId: String) {
        #if canImport(FirebaseFirestore)
        Task {
            guard let snap = try? await Firestore.firestore().collection("kullanicilar").document(wholesalerId).getDocument() else { return }
            self.wholesalerMinLimit = (snap.data()?["minSiparisTutari"] as? NSNumber)?.doubleValue ?? 0.0
        }
        #endif
    }

    // MARK: - Wholesaler Actions
    func updateMinOrderSetting(_ amount: Double) async {
        #if canImport(FirebaseFirestore)
        guard let uid = FirebaseService.shared.currentUserId else { return }
        try? await Firestore.firestore().collection("kullanicilar").document(uid).updateData(["minSiparisTutari": amount])
        showToast("Minimum sipariş tutarı güncellendi")
        #endif
    }

    func addProduct(name: String, price: Double, minQty: Int, stock: Int, category: String, imageData: Data?) async {
        #if canImport(FirebaseFirestore)
        guard let uid = FirebaseService.shared.currentUserId else { return }
        do {
            var imageUrl = ""
            if let data = imageData {
                imageUrl = try await FirebaseService.shared.uploadProductImage(data: data)
            }
            let doc = Firestore.firestore().collection("urunler").document()
            try await doc.setData([
                "id": doc.documentID,
                "toptanciId": uid,
                "ad": name.trimmingCharacters(in: .whitespacesAndNewlines),
                "fiyat": price,
                "minAlimMiktari": max(1, minQty),
                "stok": max(0, stock),
                "kategori": category.trimmingCharacters(in: .whitespacesAndNewlines),
                "gorselUrl": imageUrl,
                "eklenmeTarihi": Int64(Date().timeIntervalSince1970 * 1000),
                "aktifMi": true
            ])
            showToast("Ürün kataloğa eklendi")
        } catch {
            alertMessage = error.localizedDescription
        }
        #endif
    }

    func importCsvProducts(lines: [String]) async {
        #if canImport(FirebaseFirestore)
        guard let uid = FirebaseService.shared.currentUserId else { return }
        let parsed = CsvProductParser.shared.parse(lines: lines, toptanciId: uid, timestamp: Int64(Date().timeIntervalSince1970 * 1000))
        if parsed.products.isEmpty {
            alertMessage = "Dosya formatı hatalı. (Sütunlar: Ad,Fiyat,MinAlim,Stok,Kategori)"
            return
        }
        let db = Firestore.firestore()
        let batch = db.batch()
        for p in parsed.products {
            let ref = db.collection("urunler").document()
            batch.setData([
                "id": ref.documentID,
                "toptanciId": p.toptanciId,
                "ad": p.ad,
                "fiyat": p.fiyat,
                "minAlimMiktari": Int(p.minAlimMiktari),
                "stok": Int(p.stok),
                "kategori": p.kategori,
                "gorselUrl": p.gorselUrl,
                "eklenmeTarihi": p.eklenmeTarihi,
                "aktifMi": true
            ], forDocument: ref)
        }
        try? await batch.commit()
        alertMessage = "\(parsed.products.count) ürün sisteminize başarıyla işlendi!"
        #endif
    }

    func updateProduct(id: String, price: Double, stock: Int) async {
        #if canImport(FirebaseFirestore)
        try? await Firestore.firestore().collection("urunler").document(id).updateData(["fiyat": price, "stok": stock])
        showToast("Ürün bilgileri güncellendi")
        #endif
    }

    func toggleProductActive(id: String, isActive: Bool) async {
        #if canImport(FirebaseFirestore)
        try? await Firestore.firestore().collection("urunler").document(id).updateData(["aktifMi": isActive])
        #endif
    }

    func deleteProduct(id: String) async {
        #if canImport(FirebaseFirestore)
        try? await Firestore.firestore().collection("urunler").document(id).delete()
        showToast("Ürün silindi")
        #endif
    }

    func updateOrderStatus(orderId: String, status: OrderStatus) async {
        #if canImport(FirebaseFirestore)
        try? await Firestore.firestore().collection("siparisler").document(orderId).updateData(["durum": status.raw])
        showToast("Sipariş durumu: \(status.raw)")
        #endif
    }

    func cancelAndRefundOrder(_ order: SharedSiparis) async {
        #if canImport(FirebaseFirestore)
        if order.status == .cancelled { return }
        let db = Firestore.firestore()
        let batch = db.batch()
        let orderRef = db.collection("siparisler").document(order.siparisId)
        batch.updateData(["durum": OrderStatus.cancelled.raw], forDocument: orderRef)

        let customerRef = db.collection("kullanicilar").document(order.musteriUid)
        batch.updateData(["cariLimit": FieldValue.increment(order.toplamTutar)], forDocument: customerRef)

        let itemsToRestore = AnalyticsEngine.shared.extractOrderItems(order: order)
        for item in itemsToRestore {
            let pid = !item.urunId.isEmpty ? item.urunId : (wholesalerProducts.first { $0.ad.caseInsensitiveCompare(item.urunAdi) == .orderedSame }?.id ?? "")
            if !pid.isEmpty && item.adet > 0 {
                let pRef = db.collection("urunler").document(pid)
                batch.updateData(["stok": FieldValue.increment(Int64(item.adet))], forDocument: pRef)
            }
        }
        try? await batch.commit()
        alertMessage = "Sipariş iptal edildi; \(CurrencyFormatter.shared.formatTRY(amount: order.toplamTutar)) ve stoklar iade edildi."
        #endif
    }

    func fetchWholesalerCustomers() async {
        #if canImport(FirebaseFirestore)
        guard let snap = try? await Firestore.firestore().collection("kullanicilar").whereField("rol", isEqualTo: "musteri").getDocuments() else { return }
        wholesalerCustomers = snap.documents.map { doc in
            let d = doc.data()
            let limit = (d["cariLimit"] as? NSNumber)?.doubleValue ?? 50000.0
            return SharedMusteri(
                uid: doc.documentID,
                sirketUnvani: (d["sirketUnvani"] as? String) ?? "Belirtilmemiş Şirket",
                yetkiliKisi: (d["yetkiliKisi"] as? String) ?? "-",
                telefon: (d["telefon"] as? String) ?? "-",
                email: (d["email"] as? String) ?? "-",
                vergiNo: (d["vergiNo"] as? String) ?? "-",
                vergiDairesi: (d["vergiDairesi"] as? String) ?? "-",
                cariLimit: limit,
                maxCariLimit: (d["maxCariLimit"] as? NSNumber)?.doubleValue ?? max(50000.0, limit),
                iskontoOrani: (d["iskontoOrani"] as? NSNumber)?.doubleValue ?? 0.0
            )
        }
        #endif
    }

    func updateCustomerLimit(uid: String, newLimit: Double) async {
        #if canImport(FirebaseFirestore)
        try? await Firestore.firestore().collection("kullanicilar").document(uid).updateData([
            "cariLimit": newLimit,
            "maxCariLimit": newLimit
        ])
        await fetchWholesalerCustomers()
        showToast("Cari limit güncellendi")
        #endif
    }

    func updateCustomerDiscount(uid: String, discount: Double) async {
        #if canImport(FirebaseFirestore)
        try? await Firestore.firestore().collection("kullanicilar").document(uid).updateData(["iskontoOrani": discount])
        await fetchWholesalerCustomers()
        showToast("Müşteriye %\(Int(discount)) iskonto tanımlandı")
        #endif
    }

    func recordPayment(customerUid: String, amount: Double, note: String) async {
        #if canImport(FirebaseFirestore)
        guard let wholesalerId = FirebaseService.shared.currentUserId else { return }
        let db = Firestore.firestore()
        let batch = db.batch()
        let cRef = db.collection("kullanicilar").document(customerUid)
        batch.updateData(["cariLimit": FieldValue.increment(amount)], forDocument: cRef)
        let mRef = db.collection("cari_hareketler").document()
        batch.setData([
            "islemId": mRef.documentID,
            "musteriUid": customerUid,
            "toptanciId": wholesalerId,
            "islemTuru": "Tahsilat",
            "tutar": amount,
            "aciklama": note,
            "tarih": Int64(Date().timeIntervalSince1970 * 1000)
        ], forDocument: mRef)
        try? await batch.commit()
        await fetchWholesalerCustomers()
        showToast("Tahsilat işlendi")
        #endif
    }

    func fetchCustomerMovements(customerUid: String) async {
        #if canImport(FirebaseFirestore)
        guard let snap = try? await Firestore.firestore().collection("cari_hareketler")
            .whereField("musteriUid", isEqualTo: customerUid).getDocuments() else { return }
        customerMovements = snap.documents.map { doc in
            let d = doc.data()
            return SharedCariHareket(
                islemId: doc.documentID,
                musteriUid: (d["musteriUid"] as? String) ?? "",
                toptanciId: (d["toptanciId"] as? String) ?? "",
                islemTuru: (d["islemTuru"] as? String) ?? "",
                tutar: (d["tutar"] as? NSNumber)?.doubleValue ?? 0.0,
                aciklama: (d["aciklama"] as? String) ?? "",
                tarih: (d["tarih"] as? NSNumber)?.int64Value ?? 0
            )
        }.sorted { $0.tarih > $1.tarih }
        #endif
    }

    // MARK: - Firestore Mappers (NSNumber-safe)
    #if canImport(FirebaseFirestore)
    nonisolated private static func mapProduct(doc: QueryDocumentSnapshot) -> SharedUrun {
        let d = doc.data()
        return SharedUrun(
            id: doc.documentID,
            toptanciId: (d["toptanciId"] as? String) ?? "",
            ad: (d["ad"] as? String) ?? "",
            fiyat: (d["fiyat"] as? NSNumber)?.doubleValue ?? 0.0,
            minAlimMiktari: (d["minAlimMiktari"] as? NSNumber)?.int32Value ?? 1,
            stok: (d["stok"] as? NSNumber)?.int32Value ?? 0,
            kategori: (d["kategori"] as? String) ?? "",
            gorselUrl: (d["gorselUrl"] as? String) ?? "",
            eklenmeTarihi: (d["eklenmeTarihi"] as? NSNumber)?.int64Value ?? 0,
            aktifMi: (d["aktifMi"] as? Bool) ?? true
        )
    }

    nonisolated private static func mapOrder(doc: QueryDocumentSnapshot) -> SharedSiparis {
        let d = doc.data()
        let rawItems = (d["kalemler"] as? [[String: Any]]) ?? []
        let items = rawItems.map { item in
            SharedSiparisKalemi(
                urunId: (item["urunId"] as? String) ?? "",
                urunAdi: (item["urunAdi"] as? String) ?? "",
                adet: (item["adet"] as? NSNumber)?.int32Value ?? 0,
                birimFiyat: (item["birimFiyat"] as? NSNumber)?.doubleValue ?? 0.0
            )
        }
        return SharedSiparis(
            siparisId: doc.documentID,
            musteriUid: (d["musteriUid"] as? String) ?? "",
            musteriEmail: (d["musteriEmail"] as? String) ?? "",
            sirketUnvani: (d["sirketUnvani"] as? String) ?? "",
            teslimatAdresi: (d["teslimatAdresi"] as? String) ?? "",
            vergiNo: (d["vergiNo"] as? String) ?? "",
            vergiDairesi: (d["vergiDairesi"] as? String) ?? "",
            yetkiliKisi: (d["yetkiliKisi"] as? String) ?? "",
            telefon: (d["telefon"] as? String) ?? "",
            toptanciId: (d["toptanciId"] as? String) ?? "",
            siparisOzeti: (d["siparisOzeti"] as? String) ?? "",
            kalemler: items,
            toplamTutar: (d["toplamTutar"] as? NSNumber)?.doubleValue ?? 0.0,
            uygulananIskonto: (d["uygulananIskonto"] as? NSNumber)?.doubleValue ?? 0.0,
            durum: (d["durum"] as? String) ?? OrderStatus.preparing.raw,
            tarih: (d["tarih"] as? NSNumber)?.int64Value ?? 0
        )
    }
    #endif
}
