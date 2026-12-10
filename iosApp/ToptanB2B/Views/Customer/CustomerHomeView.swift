import SwiftUI
import Shared

struct CustomerHomeView: View {
    @EnvironmentObject var appState: AppState
    @State private var searchText = ""
    @State private var selectedCategory = "Tümü"

    private var categories: [String] {
        var cats = ["Tümü", "Favorilerim"]
        let dynamic = Set(appState.allActiveProducts.map { $0.kategori }.filter { !$0.isEmpty }).sorted()
        cats.append(contentsOf: dynamic)
        return cats
    }

    private var filteredProducts: [SharedUrun] {
        appState.allActiveProducts.filter { product in
            let sellerName = appState.wholesalerName(for: product.toptanciId)
            let matchesSearch = searchText.isEmpty ||
                product.ad.localizedCaseInsensitiveContains(searchText) ||
                product.kategori.localizedCaseInsensitiveContains(searchText) ||
                sellerName.localizedCaseInsensitiveContains(searchText)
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
    }

    private let gridColumns = [
        GridItem(.flexible(), spacing: 12),
        GridItem(.flexible(), spacing: 12)
    ]

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                // Trendyol-style Sticky Top Search Header
                VStack(spacing: 10) {
                    HStack {
                        HStack(spacing: 6) {
                            Text("toptan")
                                .font(.title2.weight(.heavy))
                                .foregroundColor(ToptanTheme.trendyolOrange)
                            Text("B2B")
                                .font(.caption.weight(.black))
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(ToptanTheme.trendyolOrangeSoft)
                                .foregroundColor(ToptanTheme.trendyolOrangeDark)
                                .cornerRadius(6)
                        }
                        Spacer()
                        HStack(spacing: 6) {
                            if appState.discountRate > 0 {
                                Text("%\(Int(appState.discountRate)) VIP")
                                    .font(.caption2.bold())
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 4)
                                    .background(ToptanTheme.emerald.opacity(0.15))
                                    .foregroundColor(ToptanTheme.emerald)
                                    .cornerRadius(8)
                            }
                            Text("Limit: \(CurrencyFormatter.shared.formatTRY(amount: appState.customerProfile.cariLimit))")
                                .font(.caption2.bold())
                                .padding(.horizontal, 8)
                                .padding(.vertical, 4)
                                .background(Color(.tertiarySystemFill))
                                .foregroundColor(.primary)
                                .cornerRadius(8)
                        }
                    }

                    // Pill Search Bar
                    HStack(spacing: 8) {
                        Image(systemName: "magnifyingglass")
                            .foregroundColor(ToptanTheme.trendyolOrange)
                        TextField("Ürün, kategori veya toptancı ara...", text: $searchText)
                            .font(.subheadline)
                            .autocorrectionDisabled()
                        if !searchText.isEmpty {
                            Button {
                                searchText = ""
                            } label: {
                                Image(systemName: "xmark.circle.fill")
                                    .foregroundColor(.secondary)
                            }
                        }
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 10)
                    .background(Color(.secondarySystemBackground))
                    .cornerRadius(12)
                }
                .padding(.horizontal, 14)
                .padding(.top, 8)
                .padding(.bottom, 10)
                .background(Color(.systemBackground))

                ScrollView {
                    VStack(alignment: .leading, spacing: 18) {
                        // Category Chips
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 8) {
                                ForEach(categories, id: \.self) { category in
                                    Button {
                                        withAnimation(.easeInOut(duration: 0.2)) {
                                            selectedCategory = category
                                        }
                                    } label: {
                                        HStack(spacing: 5) {
                                            if category == "Favorilerim" {
                                                Image(systemName: "heart.fill")
                                                    .font(.caption2)
                                            }
                                            Text(category)
                                                .font(.caption.weight(.semibold))
                                        }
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
                        }
                        .padding(.top, 8)

                        // Promo Banners (shown when not searching)
                        if searchText.isEmpty && selectedCategory == "Tümü" {
                            ScrollView(.horizontal, showsIndicators: false) {
                                HStack(spacing: 12) {
                                    promoBanner(
                                        title: "Açık Hesapla Hızlı Tedarik",
                                        subtitle: "Kullanılabilir limitiniz: \(CurrencyFormatter.shared.formatTRY(amount: appState.customerProfile.cariLimit))",
                                        badge: "CARİ AVANTAJ",
                                        colors: [ToptanTheme.trendyolOrange, ToptanTheme.trendyolOrangeDark]
                                    )
                                    promoBanner(
                                        title: "Aynı Gün Kargo & Sevkiyat",
                                        subtitle: "Onaylı toptancılardan doğrudan işletmenize teslimat",
                                        badge: "HIZLI TESLİMAT",
                                        colors: [Color(hex: 0x1E293B), Color(hex: 0x0F172A)]
                                    )
                                    if appState.discountRate > 0 {
                                        promoBanner(
                                            title: "Size Özel %\(Int(appState.discountRate)) VIP İskonto",
                                            subtitle: "Tüm sepet ve ürünlerde otomatik indirim uygulanır",
                                            badge: "VIP FIRSAT",
                                            colors: [ToptanTheme.emerald, Color(hex: 0x059669)]
                                        )
                                    }
                                }
                                .padding(.horizontal, 14)
                            }

                            // Wholesaler Storefronts
                            VStack(alignment: .leading, spacing: 10) {
                                HStack {
                                    Text("Toptancı Mağazaları")
                                        .font(.headline.bold())
                                    Spacer()
                                    Text("\(appState.wholesalers.count) Mağaza")
                                        .font(.caption)
                                        .foregroundColor(.secondary)
                                }
                                .padding(.horizontal, 14)

                                if appState.wholesalers.isEmpty {
                                    Text("Henüz kayıtlı toptancı bulunmuyor.")
                                        .font(.subheadline)
                                        .foregroundColor(.secondary)
                                        .padding(.horizontal, 14)
                                } else {
                                    ScrollView(.horizontal, showsIndicators: false) {
                                        HStack(spacing: 12) {
                                            ForEach(appState.wholesalers, id: \.id) { wholesaler in
                                                NavigationLink {
                                                    CatalogView(wholesaler: wholesaler)
                                                } label: {
                                                    VStack(alignment: .leading, spacing: 8) {
                                                        HStack(spacing: 8) {
                                                            Circle()
                                                                .fill(ToptanTheme.trendyolOrangeSoft)
                                                                .frame(width: 38, height: 38)
                                                                .overlay {
                                                                    Image(systemName: "storefront.fill")
                                                                        .foregroundColor(ToptanTheme.trendyolOrange)
                                                                }
                                                            Spacer()
                                                            Image(systemName: "checkmark.seal.fill")
                                                                .font(.caption)
                                                                .foregroundColor(ToptanTheme.emerald)
                                                        }
                                                        Text(wholesaler.ad)
                                                            .font(.subheadline.bold())
                                                            .foregroundColor(.primary)
                                                            .lineLimit(1)
                                                        Text("Min. Sepet: \(CurrencyFormatter.shared.formatTRY(amount: wholesaler.minSiparisTutari))")
                                                            .font(.caption2)
                                                            .foregroundColor(.secondary)
                                                    }
                                                    .frame(width: 165)
                                                    .padding(12)
                                                    .background(Color(.systemBackground))
                                                    .cornerRadius(14)
                                                    .shadow(color: .black.opacity(0.04), radius: 6, y: 2)
                                                }
                                            }
                                        }
                                        .padding(.horizontal, 14)
                                    }
                                }
                            }
                        }

                        // 2-Column Product Grid
                        VStack(alignment: .leading, spacing: 10) {
                            HStack {
                                Text(searchText.isEmpty ? "Sizin İçin Seçtiklerimiz" : "Arama Sonuçları (\(filteredProducts.count))")
                                    .font(.headline.bold())
                                Spacer()
                            }
                            .padding(.horizontal, 14)

                            if filteredProducts.isEmpty {
                                ContentUnavailableView(
                                    "Ürün Bulunamadı",
                                    systemImage: "magnifyingglass",
                                    description: Text("Farklı bir arama terimi veya kategori deneyebilirsiniz.")
                                )
                                .padding(.top, 20)
                            } else {
                                LazyVGrid(columns: gridColumns, spacing: 12) {
                                    ForEach(filteredProducts, id: \.id) { product in
                                        TrendyolProductCard(product: product)
                                    }
                                }
                                .padding(.horizontal, 14)
                            }
                        }
                    }
                    .padding(.bottom, 20)
                }
                .background(ToptanTheme.pageBackground)
            }
            .navigationBarHidden(true)
        }
    }

    private func promoBanner(title: String, subtitle: String, badge: String, colors: [Color]) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(badge)
                .font(.system(size: 10, weight: .heavy))
                .padding(.horizontal, 8)
                .padding(.vertical, 3)
                .background(Color.white.opacity(0.22))
                .foregroundColor(.white)
                .cornerRadius(6)
            Text(title)
                .font(.headline.bold())
                .foregroundColor(.white)
            Text(subtitle)
                .font(.caption)
                .foregroundColor(.white.opacity(0.9))
                .lineLimit(2)
        }
        .frame(width: 270, alignment: .leading)
        .padding(16)
        .background(LinearGradient(colors: colors, startPoint: .topLeading, endPoint: .bottomTrailing))
        .cornerRadius(16)
    }
}

struct TrendyolProductCard: View {
    @EnvironmentObject var appState: AppState
    let product: SharedUrun

    private var isFavorite: Bool {
        appState.favoriteProductIds.contains(product.id)
    }

    private var qtyInCart: Int32 {
        appState.cartQuantity(for: product.id)
    }

    private var outOfStock: Bool {
        product.stok < product.minAlimMiktari
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            NavigationLink {
                ProductDetailView(product: product)
            } label: {
                VStack(alignment: .leading, spacing: 8) {
                    ZStack(alignment: .top) {
                        ProductAsyncImage(urlString: product.gorselUrl)
                            .frame(height: 145)
                            .frame(maxWidth: .infinity)
                            .clipped()
                            .cornerRadius(10)

                        HStack {
                            if outOfStock {
                                badge("Tükendi", color: .gray)
                            } else if product.stok <= product.minAlimMiktari * 3 {
                                badge("Son \(product.stok) Adet", color: ToptanTheme.dangerRed)
                            } else {
                                badge("Hızlı Teslimat", color: ToptanTheme.emerald)
                            }
                            Spacer()
                            Button {
                                appState.toggleFavorite(product.id)
                            } label: {
                                Image(systemName: isFavorite ? "heart.fill" : "heart")
                                    .font(.caption.bold())
                                    .foregroundColor(isFavorite ? ToptanTheme.trendyolOrange : .gray)
                                    .padding(7)
                                    .background(Color(.systemBackground).opacity(0.92))
                                    .clipShape(Circle())
                                    .shadow(color: .black.opacity(0.1), radius: 3)
                            }
                            .buttonStyle(.plain)
                        }
                        .padding(6)
                    }

                    Text(appState.wholesalerName(for: product.toptanciId))
                        .font(.caption2.weight(.semibold))
                        .foregroundColor(.secondary)
                        .lineLimit(1)

                    Text(product.ad)
                        .font(.subheadline.weight(.semibold))
                        .foregroundColor(.primary)
                        .lineLimit(2)
                        .frame(height: 36, alignment: .topLeading)

                    HStack(spacing: 4) {
                        Text("Min. \(product.minAlimMiktari) Adet")
                            .font(.system(size: 10, weight: .bold))
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(ToptanTheme.trendyolOrangeSoft)
                            .foregroundColor(ToptanTheme.trendyolOrangeDark)
                            .cornerRadius(4)

                        if !product.kategori.isEmpty {
                            Text(product.kategori)
                                .font(.system(size: 10))
                                .foregroundColor(.secondary)
                                .lineLimit(1)
                        }
                    }

                    if appState.discountRate > 0 {
                        VStack(alignment: .leading, spacing: 1) {
                            Text(CurrencyFormatter.shared.formatTRY(amount: product.fiyat))
                                .font(.caption2)
                                .strikethrough()
                                .foregroundColor(.secondary)
                            Text(CurrencyFormatter.shared.formatTRY(amount: appState.discountedPrice(for: product.fiyat)))
                                .font(.headline.bold())
                                .foregroundColor(ToptanTheme.trendyolOrange)
                        }
                    } else {
                        Text(CurrencyFormatter.shared.formatTRY(amount: product.fiyat))
                            .font(.headline.bold())
                            .foregroundColor(ToptanTheme.trendyolOrange)
                    }
                }
            }
            .buttonStyle(.plain)

            // Bottom Cart Action / Stepper
            if qtyInCart > 0 {
                HStack {
                    Button {
                        appState.decrementCartItem(product.id)
                    } label: {
                        Image(systemName: "minus")
                            .font(.caption.bold())
                            .frame(width: 28, height: 28)
                            .foregroundColor(.white)
                    }
                    Spacer()
                    Text("\(qtyInCart) Adet")
                        .font(.caption.bold())
                        .foregroundColor(.white)
                    Spacer()
                    Button {
                        appState.incrementCartItem(product.id)
                    } label: {
                        Image(systemName: "plus")
                            .font(.caption.bold())
                            .frame(width: 28, height: 28)
                            .foregroundColor(.white)
                    }
                }
                .padding(.horizontal, 4)
                .frame(height: 34)
                .background(ToptanTheme.trendyolOrange)
                .cornerRadius(8)
            } else {
                Button {
                    appState.addToCart(product)
                } label: {
                    Text(outOfStock ? "Stok Yok" : "Sepete Ekle")
                        .font(.caption.bold())
                        .frame(maxWidth: .infinity)
                        .frame(height: 34)
                        .background(outOfStock ? Color.gray.opacity(0.3) : ToptanTheme.trendyolOrangeSoft)
                        .foregroundColor(outOfStock ? .secondary : ToptanTheme.trendyolOrangeDark)
                        .cornerRadius(8)
                }
                .disabled(outOfStock)
                .buttonStyle(.plain)
            }
        }
        .padding(10)
        .background(Color(.systemBackground))
        .cornerRadius(14)
        .shadow(color: .black.opacity(0.05), radius: 6, y: 2)
    }

    private func badge(_ text: String, color: Color) -> some View {
        Text(text)
            .font(.system(size: 9, weight: .bold))
            .padding(.horizontal, 6)
            .padding(.vertical, 3)
            .background(color)
            .foregroundColor(.white)
            .cornerRadius(5)
    }
}

struct ProductAsyncImage: View {
    let urlString: String

    var body: some View {
        if let url = URL(string: urlString), !urlString.isEmpty {
            AsyncImage(url: url) { phase in
                switch phase {
                case .success(let image):
                    image.resizable().scaledToFill()
                case .empty:
                    ZStack {
                        Color(.tertiarySystemFill)
                        ProgressView().scaleEffect(0.8)
                    }
                default:
                    placeholder
                }
            }
        } else {
            placeholder
        }
    }

    private var placeholder: some View {
        ZStack {
            Color(.tertiarySystemFill)
            Image(systemName: "shippingbox.fill")
                .font(.title2)
                .foregroundColor(.secondary)
        }
    }
}
