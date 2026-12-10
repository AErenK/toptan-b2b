import SwiftUI
import Shared

struct CustomerTabView: View {
    @EnvironmentObject var appState: AppState
    @State private var selectedTab = 0

    var body: some View {
        TabView(selection: $selectedTab) {
            CustomerHomeView()
                .tabItem { Label("Keşfet", systemImage: "house.fill") }
                .tag(0)

            FavoritesView()
                .tabItem { Label("Favoriler", systemImage: "heart.fill") }
                .tag(1)

            CartView()
                .tabItem { Label("Sepetim", systemImage: "cart.fill") }
                .badge(appState.cartItems.count)
                .tag(2)

            OrdersView(onNavigateToCart: { selectedTab = 2 })
                .tabItem { Label("Siparişler", systemImage: "shippingbox.fill") }
                .tag(3)

            ProfileView(onNavigateToOrders: { selectedTab = 3 })
                .tabItem { Label("Hesabım", systemImage: "person.fill") }
                .tag(4)
        }
        .tint(ToptanTheme.trendyolOrange)
    }
}

struct FavoritesView: View {
    @EnvironmentObject var appState: AppState

    private var favoriteProducts: [SharedUrun] {
        appState.allActiveProducts.filter { appState.favoriteProductIds.contains($0.id) }
    }

    private let columns = [
        GridItem(.flexible(), spacing: 12),
        GridItem(.flexible(), spacing: 12)
    ]

    var body: some View {
        NavigationStack {
            Group {
                if favoriteProducts.isEmpty {
                    ContentUnavailableView(
                        "Favori Ürününüz Yok",
                        systemImage: "heart.slash",
                        description: Text("Beğendiğiniz ürünlerin sağ üstündeki kalp ikonuna dokunarak favorilerinize ekleyebilirsiniz.")
                    )
                } else {
                    ScrollView {
                        LazyVGrid(columns: columns, spacing: 12) {
                            ForEach(favoriteProducts, id: \.id) { product in
                                TrendyolProductCard(product: product)
                            }
                        }
                        .padding(14)
                    }
                    .background(ToptanTheme.pageBackground)
                }
            }
            .navigationTitle("Favorilerim")
            .navigationBarTitleDisplayMode(.inline)
        }
    }
}
