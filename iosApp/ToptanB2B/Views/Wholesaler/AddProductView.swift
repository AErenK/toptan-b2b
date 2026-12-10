import SwiftUI
import PhotosUI
import UniformTypeIdentifiers
import UIKit

struct AddProductView: View {
    @EnvironmentObject var appState: AppState
    @Environment(\.dismiss) private var dismiss

    @State private var name = ""
    @State private var priceText = ""
    @State private var minQtyText = "1"
    @State private var stockText = ""
    @State private var category = ""
    @State private var selectedPhoto: PhotosPickerItem?
    @State private var imageData: Data?
    @State private var showCsvImporter = false
    @State private var isSaving = false

    var body: some View {
        Form {
            Section("Ürün Fotoğrafı") {
                PhotosPicker(selection: $selectedPhoto, matching: .images) {
                    HStack {
                        if let data = imageData, let uiImg = UIImage(data: data) {
                            Image(uiImage: uiImg)
                                .resizable()
                                .scaledToFill()
                                .frame(width: 64, height: 64)
                                .clipped()
                                .cornerRadius(10)
                        } else {
                            Image(systemName: "photo.badge.plus")
                                .font(.title2)
                                .foregroundColor(ToptanTheme.trendyolOrange)
                        }
                        Text(imageData == nil ? "Fotoğraf Seç" : "Fotoğrafı Değiştir")
                    }
                }
                .onChange(of: selectedPhoto) { _, newItem in
                    Task {
                        if let raw = try? await newItem?.loadTransferable(type: Data.self) {
                            imageData = Self.compressImageData(raw)
                        }
                    }
                }
            }

            Section("Ürün Bilgileri") {
                TextField("Ürün Adı", text: $name)
                TextField("Fiyat (₺)", text: $priceText).keyboardType(.decimalPad)
                TextField("Minimum Alım Adedi", text: $minQtyText).keyboardType(.numberPad)
                TextField("Stok Adedi", text: $stockText).keyboardType(.numberPad)
                TextField("Kategori", text: $category)
            }

            Section {
                Button {
                    guard let price = priceText.toLocaleDouble(),
                          let minQty = Int(minQtyText.trimmingCharacters(in: .whitespacesAndNewlines)),
                          let stock = Int(stockText.trimmingCharacters(in: .whitespacesAndNewlines)),
                          !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
                        appState.alertMessage = "Lütfen tüm alanları geçerli şekilde doldurun."
                        return
                    }
                    Task {
                        isSaving = true
                        await appState.addProduct(name: name, price: price, minQty: minQty, stock: stock, category: category, imageData: imageData)
                        isSaving = false
                        dismiss()
                    }
                } label: {
                    HStack {
                        if isSaving { ProgressView() }
                        Text(isSaving ? "Kaydediliyor..." : "Ürünü Kataloğa Ekle")
                            .bold()
                    }
                    .frame(maxWidth: .infinity)
                }
                .disabled(isSaving)
            }

            Section("Toplu Yükleme") {
                Button {
                    showCsvImporter = true
                } label: {
                    Label("CSV Dosyasından Toplu Yükle", systemImage: "doc.text.fill")
                }
            }
        }
        .navigationTitle("Yeni Ürün Ekle")
        .fileImporter(isPresented: $showCsvImporter, allowedContentTypes: [.commaSeparatedText, .plainText]) { result in
            if case .success(let url) = result {
                let accessed = url.startAccessingSecurityScopedResource()
                defer { if accessed { url.stopAccessingSecurityScopedResource() } }
                if let content = try? String(contentsOf: url, encoding: .utf8) {
                    let lines = content.components(separatedBy: .newlines)
                    Task {
                        await appState.importCsvProducts(lines: lines)
                        dismiss()
                    }
                }
            }
        }
    }

    private static func compressImageData(_ data: Data) -> Data {
        guard let image = UIImage(data: data) else { return data }
        let maxDim: CGFloat = 1280
        let size = image.size
        let scale = min(1.0, maxDim / max(size.width, size.height))
        let targetSize = CGSize(width: size.width * scale, height: size.height * scale)

        let renderer = UIGraphicsImageRenderer(size: targetSize)
        let resized = renderer.image { _ in
            image.draw(in: CGRect(origin: .zero, size: targetSize))
        }
        return resized.jpegData(compressionQuality: 0.78) ?? data
    }
}
