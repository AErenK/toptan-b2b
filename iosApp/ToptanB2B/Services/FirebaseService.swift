import Foundation
import Shared
#if canImport(FirebaseAuth)
import FirebaseAuth
#endif
#if canImport(FirebaseFirestore)
import FirebaseFirestore
#endif
#if canImport(FirebaseStorage)
import FirebaseStorage
#endif

@MainActor
final class FirebaseService {
    static let shared = FirebaseService()
    private init() {}

    var currentUserId: String? {
        #if canImport(FirebaseAuth)
        return Auth.auth().currentUser?.uid
        #else
        return nil
        #endif
    }

    var currentUserEmail: String? {
        #if canImport(FirebaseAuth)
        return Auth.auth().currentUser?.email
        #else
        return nil
        #endif
    }

    func signIn(email: String, password: String) async throws -> (uid: String, rol: UserRole, altRol: SubRole) {
        #if canImport(FirebaseAuth) && canImport(FirebaseFirestore)
        let result = try await Auth.auth().signIn(
            withEmail: email.trimmingCharacters(in: .whitespacesAndNewlines),
            password: password.trimmingCharacters(in: .whitespacesAndNewlines)
        )
        let uid = result.user.uid
        let doc = try await Firestore.firestore().collection("kullanicilar").document(uid).getDocument()
        guard doc.exists, let data = doc.data() else {
            try? Auth.auth().signOut()
            throw NSError(domain: "ToptanB2B", code: 404, userInfo: [NSLocalizedDescriptionKey: "Kullanıcı profili bulunamadı."])
        }
        let rol = UserRole.companion.fromRaw(raw: data["rol"] as? String)
        let altRol = SubRole.companion.fromRaw(raw: data["altRol"] as? String)
        return (uid, rol, altRol)
        #else
        throw NSError(domain: "ToptanB2B", code: 501, userInfo: [NSLocalizedDescriptionKey: "Firebase iOS SDK henüz projeye eklenmedi."])
        #endif
    }

    func signUp(
        email: String,
        password: String,
        rol: UserRole,
        sirketUnvani: String,
        vergiDairesi: String,
        vergiNo: String,
        adres: String,
        yetkiliKisi: String,
        telefon: String
    ) async throws -> String {
        #if canImport(FirebaseAuth) && canImport(FirebaseFirestore)
        let cleanEmail = email.trimmingCharacters(in: .whitespacesAndNewlines)
        let result = try await Auth.auth().createUser(
            withEmail: cleanEmail,
            password: password.trimmingCharacters(in: .whitespacesAndNewlines)
        )
        let uid = result.user.uid
        let userData: [String: Any] = [
            "email": cleanEmail,
            "rol": rol.raw,
            "altRol": SubRole.patron.raw,
            "sirketUnvani": sirketUnvani.trimmingCharacters(in: .whitespacesAndNewlines),
            "vergiDairesi": vergiDairesi.trimmingCharacters(in: .whitespacesAndNewlines),
            "vergiNo": vergiNo.trimmingCharacters(in: .whitespacesAndNewlines),
            "adres": adres.trimmingCharacters(in: .whitespacesAndNewlines),
            "yetkiliKisi": yetkiliKisi.trimmingCharacters(in: .whitespacesAndNewlines),
            "telefon": telefon.trimmingCharacters(in: .whitespacesAndNewlines),
            "cariLimit": 50000.0,
            "maxCariLimit": 50000.0,
            "iskontoOrani": 0.0,
            "kayitTarihi": Int64(Date().timeIntervalSince1970 * 1000)
        ]
        try await Firestore.firestore().collection("kullanicilar").document(uid).setData(userData)
        return uid
        #else
        throw NSError(domain: "ToptanB2B", code: 501, userInfo: [NSLocalizedDescriptionKey: "Firebase iOS SDK henüz projeye eklenmedi."])
        #endif
    }

    func resetPassword(email: String) async throws {
        #if canImport(FirebaseAuth)
        try await Auth.auth().sendPasswordReset(withEmail: email.trimmingCharacters(in: .whitespacesAndNewlines))
        #else
        throw NSError(domain: "ToptanB2B", code: 501, userInfo: [NSLocalizedDescriptionKey: "Firebase iOS SDK henüz projeye eklenmedi."])
        #endif
    }

    func signOut() {
        #if canImport(FirebaseAuth)
        try? Auth.auth().signOut()
        #endif
    }

    func fetchCurrentUserRole() async throws -> (rol: UserRole, altRol: SubRole)? {
        #if canImport(FirebaseAuth) && canImport(FirebaseFirestore)
        guard let uid = Auth.auth().currentUser?.uid else { return nil }
        let doc = try await Firestore.firestore().collection("kullanicilar").document(uid).getDocument()
        guard doc.exists, let data = doc.data() else { return nil }
        let rol = UserRole.companion.fromRaw(raw: data["rol"] as? String)
        let altRol = SubRole.companion.fromRaw(raw: data["altRol"] as? String)
        return (rol, altRol)
        #else
        return nil
        #endif
    }

    func uploadProductImage(data: Data) async throws -> String {
        #if canImport(FirebaseStorage)
        let ref = Storage.storage().reference().child("urun_gorselleri/\(UUID().uuidString).jpg")
        let metadata = StorageMetadata()
        metadata.contentType = "image/jpeg"
        _ = try await ref.putDataAsync(data, metadata: metadata)
        let url = try await ref.downloadURL()
        return url.absoluteString
        #else
        return ""
        #endif
    }

    func placeOrderTransaction(
        items: [SharedSepetOgesi],
        totalAmount: Double,
        discountRate: Double,
        wholesalerId: String
    ) async throws {
        #if canImport(FirebaseAuth) && canImport(FirebaseFirestore)
        guard let user = Auth.auth().currentUser else {
            throw NSError(domain: "ToptanB2B", code: 401, userInfo: [NSLocalizedDescriptionKey: "Oturum açmadan sipariş veremezsiniz."])
        }
        let db = Firestore.firestore()
        let userRef = db.collection("kullanicilar").document(user.uid)
        let orderRef = db.collection("siparisler").document()
        let summary = CartEngine.shared.buildOrderSummary(items: items)
        let kalemMaps = CartEngine.shared.buildOrderItems(items: items, discountRate: discountRate).map { item in
            [
                "urunId": item.urunId,
                "urunAdi": item.urunAdi,
                "adet": Int(item.adet),
                "birimFiyat": item.birimFiyat
            ] as [String: Any]
        }

        _ = try await db.runTransaction { transaction, errorPointer in
            let userSnap: DocumentSnapshot
            do {
                userSnap = try transaction.getDocument(userRef)
            } catch let err as NSError {
                errorPointer?.pointee = err
                return nil
            }

            let currentLimit = (userSnap.data()?["cariLimit"] as? NSNumber)?.doubleValue ?? 50000.0
            if totalAmount > currentLimit {
                errorPointer?.pointee = NSError(
                    domain: "ToptanB2B",
                    code: 400,
                    userInfo: [NSLocalizedDescriptionKey: "Cari limitiniz yetersiz! (Kalan Limit: \(Int(currentLimit)) ₺)"]
                )
                return nil
            }

            var productRefsAndSnaps: [(SharedSepetOgesi, DocumentReference, Int64)] = []
            for item in items {
                let pRef = db.collection("urunler").document(item.urun.id)
                let pSnap: DocumentSnapshot
                do {
                    pSnap = try transaction.getDocument(pRef)
                } catch let err as NSError {
                    errorPointer?.pointee = err
                    return nil
                }
                let currentStock = (pSnap.data()?["stok"] as? NSNumber)?.int64Value ?? 0
                if currentStock < Int64(item.secilenMiktar) {
                    errorPointer?.pointee = NSError(
                        domain: "ToptanB2B",
                        code: 400,
                        userInfo: [NSLocalizedDescriptionKey: "\(item.urun.ad) için yeterli stok kalmadı (Mevcut: \(currentStock))."]
                    )
                    return nil
                }
                productRefsAndSnaps.append((item, pRef, currentStock))
            }

            for (item, pRef, currentStock) in productRefsAndSnaps {
                transaction.updateData(["stok": currentStock - Int64(item.secilenMiktar)], forDocument: pRef)
            }

            transaction.updateData(["cariLimit": currentLimit - totalAmount], forDocument: userRef)

            let userData = userSnap.data() ?? [:]
            let orderData: [String: Any] = [
                "siparisId": orderRef.documentID,
                "musteriUid": user.uid,
                "musteriEmail": user.email ?? "Bilinmiyor",
                "sirketUnvani": (userData["sirketUnvani"] as? String) ?? "Belirtilmemiş Şirket",
                "teslimatAdresi": (userData["adres"] as? String) ?? "Adres Belirtilmemiş",
                "vergiNo": (userData["vergiNo"] as? String) ?? "-",
                "vergiDairesi": (userData["vergiDairesi"] as? String) ?? "-",
                "yetkiliKisi": (userData["yetkiliKisi"] as? String) ?? "Belirtilmemiş",
                "telefon": (userData["telefon"] as? String) ?? "Belirtilmemiş",
                "toptanciId": wholesalerId,
                "siparisOzeti": summary,
                "kalemler": kalemMaps,
                "toplamTutar": totalAmount,
                "uygulananIskonto": discountRate,
                "durum": OrderStatus.preparing.raw,
                "tarih": Int64(Date().timeIntervalSince1970 * 1000)
            ]
            transaction.setData(orderData, forDocument: orderRef)
            return nil
        }
        #else
        throw NSError(domain: "ToptanB2B", code: 501, userInfo: [NSLocalizedDescriptionKey: "Firebase iOS SDK henüz projeye eklenmedi."])
        #endif
    }
}
