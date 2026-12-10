import SwiftUI
import Shared

struct CatalogView: View {
    @EnvironmentObject var appState: AppState
    let wholesaler: SharedToptanci

    @State private var searchText = ""
    @State private var selectedCategory = "Tümü"
    @State private var sortOption: SortOption = .newest

    enum SortOption: String, CaseIterable {
        case newest = "Önerilen"
        case priceAsc = "Fiyat: Artan"
        case priceDesc = "Fiyat: Azalan"
    }

    private var categories: [String] {
        var cats = ["Tümü", "Favorilerim"]
        let dynamic = Set(appState.catalogProducts.map { $0.kategori }.filter { !$0.isEmpty }).sorted()
        cats.append(contentsOf: dynamic)
        return cats
    }

    private var filteredProducts: [SharedUrun] {
        let base = appState.catalogProducts.filter { product in
            let matchesSearch = searchText.isEmpty || product.ad.localizedCaseInsensitiveContains(searchText)
            let matchesCategory: Bool
            if selectedCategory == "Tümü" {
                matchesCategory = true
            } else if selectedCategory == "Favorilerim" {
                matchesCategory = appState.favoriteProductIds.contains(product.id)
            } else {
                matchesCategory = product.kategori == selectedCategory
            }
            return matchesSearch && matchesCategory
        }

        switch sortOption {
        case .newest:
            return base.sorted { $0.eklenmeTarihi > $1.eklenmeTarihi }
        case .priceAsc:
            return base.sorted { $0.fiyat < $1.fiyat }
        case .priceDesc:
            return base.sorted { $0.fiyat > $1.fiyat }
        }
    }

    private let columns = [
        GridItem(.flexible(), spacing: 12),
        GridItem(.flexible(), spacing: 12)
    ]

    var body: some View {
        VStack(spacing: 0) {
            // Storefront Banner
            HStack(spacing: 12) {
                Circle()
                    .fill(ToptanTheme.trendyolOrangeSoft)
                    .frame(width: 44, height: 44)
                    .overlay {
                        Image(systemName: "storefront.fill")
                            .foregroundColor(ToptanTheme.trendyolOrange)
                    }
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 4) {
                        Text(wholesaler.ad)
                            .font(.subheadline.bold())
                        Image(systemName: "checkmark.seal.fill")
                            .font(.caption)
                            .foregroundColor(ToptanTheme.emerald)
                    }
                    Text("Min. Sepet: \(CurrencyFormatter.shared.formatTRY(amount: wholesaler.minSiparisTutari)) • \(appState.catalogProducts.count) Ürün")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                Spacer()
                Menu {
                    ForEach(SortOption.allCases, id: \.self) { option in
                        Button {
                            sortOption = option
                        } label: {
                            HStack {
                                Text(option.rawValue)
                                if sortOption == option {
                                    Image(systemName: "checkmark")
                                }
                            }
                        }
                    }
                } label: {
                    Label("Sırala", systemImage: "arrow.up.arrow.down")
                        .font(.caption.bold())
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(Color(.secondarySystemBackground))
                        .foregroundColor(.primary)
                        .cornerRadius(8)
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .background(Color(.systemBackground))

            // Category Pills
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(categories, id: \.self) { category in
                        Button {
                            selectedCategory = category
                        } label: {
                            Text(category)
                                .font(.caption.bold())
                                .padding(.horizontal, 14)
                                .padding(.vertical, 8)
                                .background(selectedCategory == category ? ToptanTheme.trendyolOrange : Color(.systemBackground))
                                .foregroundColor(selectedCategory == category ? .white : .primary)
                                .cornerRadius(20)
                                .overlay(
                                    RoundedRectangle(cornerRadius: 20)
                                        .stroke(selectedCategory == category ? ToptanTheme.trendyolOrange : Color(.separator).opacity(0.4), lineWidth: 1)
                                )
                        }
                    }
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
            }
            .background(ToptanTheme.pageBackground)

            ScrollView {
                if filteredProducts.isEmpty {
                    ContentUnavailableView(
                        "Ürün Bulunamadı",
                        systemImage: "shippingbox",
                        description: Text("Bu kategoride veya aramada ürün bulunamadı.")
                    )
                    .padding(.top, 40)
                } else {
                    LazyVGrid(columns: columns, spacing: 12) {
                        ForEach(filteredProducts, id: \.id) { product in
                            TrendyolProductCard(product: product)
                        }
                    }
                    .padding(14)
                }
            }
            .background(ToptanTheme.pageBackground)
        }
        .searchable(text: $searchText, prompt: "Mağazada ara...")
        .navigationTitle(wholesaler.ad)
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            appState.fetchCatalog(for: wholesaler.id)
        }
    }
}
