import SwiftUI
import Shared

struct WholesalerCatalogView: View {
    @EnvironmentObject var appState: AppState
    @State private var searchText = ""
    @State private var editingProduct: SharedUrun?
    @State private var priceText = ""
    @State private var stockText = ""

    private var filtered: [SharedUrun] {
        if searchText.isEmpty { return appState.wholesalerProducts }
        return appState.wholesalerProducts.filter { $0.ad.localizedCaseInsensitiveContains(searchText) }
    }

    var body: some View {
        List(filtered, id: \.id) { product in
            HStack(spacing: 12) {
                ProductAsyncImage(urlString: product.gorselUrl)
                    .frame(width: 56, height: 56)
                    .clipped()
                    .cornerRadius(10)

                VStack(alignment: .leading, spacing: 4) {
                    Text(product.ad).font(.headline)
                    Text("\(CurrencyFormatter.shared.formatTRY(amount: product.fiyat)) • Stok: \(product.stok)")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }

                Spacer()

                Toggle("", isOn: Binding(
                    get: { product.aktifMi },
                    set: { newVal in Task { await appState.toggleProductActive(id: product.id, isActive: newVal) } }
                ))
                .labelsHidden()

                Button {
                    priceText = "\(product.fiyat)"
                    stockText = "\(product.stok)"
                    editingProduct = product
                } label: {
                    Image(systemName: "pencil.circle.fill")
                        .font(.title3)
                        .foregroundColor(ToptanTheme.primaryBlue)
                }
                .buttonStyle(.plain)
            }
            .swipeActions {
                Button(role: .destructive) {
                    Task { await appState.deleteProduct(id: product.id) }
                } label: {
                    Label("Sil", systemImage: "trash")
                }
            }
        }
        .listStyle(.plain)
        .searchable(text: $searchText, prompt: "Katalogda ara...")
        .navigationTitle("Kataloğum")
        .alert("Ürün Güncelle", isPresented: Binding(
            get: { editingProduct != nil },
            set: { if !$0 { editingProduct = nil } }
        )) {
            TextField("Yeni Fiyat (₺)", text: $priceText).keyboardType(.decimalPad)
            TextField("Yeni Stok", text: $stockText).keyboardType(.numberPad)
            Button("Kaydet") {
                if let p = editingProduct,
                   let newPrice = priceText.toLocaleDouble(),
                   let newStock = Int(stockText.trimmingCharacters(in: .whitespacesAndNewlines)) {
                    Task { await appState.updateProduct(id: p.id, price: newPrice, stock: newStock) }
                }
                editingProduct = nil
            }
            Button("İptal", role: .cancel) { editingProduct = nil }
        }
    }
}
