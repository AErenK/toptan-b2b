import SwiftUI
import Shared

struct CartView: View {
    @EnvironmentObject var appState: AppState
    @State private var isSubmitting = false

    private var minLimitProgress: Double {
        guard appState.wholesalerMinLimit > 0 else { return 1.0 }
        return min(1.0, appState.cartTotal / appState.wholesalerMinLimit)
    }

    private var rawSubtotal: Double {
        appState.cartItems.reduce(0.0) { $0 + ($1.urun.fiyat * Double($1.secilenMiktar)) }
    }

    var body: some View {
        NavigationStack {
            Group {
                if appState.cartItems.isEmpty {
                    ContentUnavailableView(
                        "Sepetiniz Boş",
                        systemImage: "cart",
                        description: Text("Keşfet sekmesinden ürün seçerek sepetinizi oluşturabilirsiniz.")
                    )
                } else {
                    VStack(spacing: 0) {
                        if appState.wholesalerMinLimit > 0 {
                            VStack(alignment: .leading, spacing: 6) {
                                HStack {
                                    Image(systemName: appState.cartTotal >= appState.wholesalerMinLimit ? "checkmark.circle.fill" : "info.circle.fill")
                                        .foregroundColor(appState.cartTotal >= appState.wholesalerMinLimit ? ToptanTheme.emerald : ToptanTheme.trendyolOrange)
                                    Text(appState.cartTotal >= appState.wholesalerMinLimit ? "Minimum sepet tutarına ulaşıldı" : "Minimum Sepet Tutarı")
                                        .font(.caption.bold())
                                    Spacer()
                                    Text("\(CurrencyFormatter.shared.formatTRY(amount: appState.cartTotal)) / \(CurrencyFormatter.shared.formatTRY(amount: appState.wholesalerMinLimit))")
                                        .font(.caption.bold())
                                        .foregroundColor(appState.cartTotal >= appState.wholesalerMinLimit ? ToptanTheme.emerald : ToptanTheme.trendyolOrange)
                                }
                                ProgressView(value: minLimitProgress)
                                    .tint(appState.cartTotal >= appState.wholesalerMinLimit ? ToptanTheme.emerald : ToptanTheme.trendyolOrange)
                            }
                            .padding()
                            .background(Color(.secondarySystemBackground))
                        }

                        List {
                            ForEach(appState.cartItems, id: \.urun.id) { item in
                                HStack(spacing: 12) {
                                    ProductAsyncImage(urlString: item.urun.gorselUrl)
                                        .frame(width: 66, height: 66)
                                        .clipped()
                                        .cornerRadius(10)

                                    VStack(alignment: .leading, spacing: 4) {
                                        Text(item.urun.ad)
                                            .font(.subheadline.bold())
                                            .lineLimit(2)
                                        Text("\(CurrencyFormatter.shared.formatTRY(amount: item.urun.fiyat)) / adet")
                                            .font(.caption)
                                            .foregroundColor(.secondary)
                                        Text(CurrencyFormatter.shared.formatTRY(amount: item.urun.fiyat * Double(item.secilenMiktar)))
                                            .font(.subheadline.bold())
                                            .foregroundColor(ToptanTheme.trendyolOrange)
                                    }

                                    Spacer()

                                    HStack(spacing: 8) {
                                        Button { appState.decrementCartItem(item.urun.id) } label: {
                                            Image(systemName: "minus.circle")
                                                .font(.title3)
                                                .foregroundColor(.secondary)
                                        }
                                        .buttonStyle(.plain)

                                        Text("\(item.secilenMiktar)")
                                            .font(.subheadline.bold())
                                            .frame(minWidth: 26)

                                        Button { appState.incrementCartItem(item.urun.id) } label: {
                                            Image(systemName: "plus.circle.fill")
                                                .font(.title3)
                                                .foregroundColor(ToptanTheme.trendyolOrange)
                                        }
                                        .buttonStyle(.plain)
                                    }
                                }
                                .padding(.vertical, 4)
                                .swipeActions {
                                    Button(role: .destructive) {
                                        appState.removeFromCart(item.urun.id)
                                    } label: {
                                        Label("Sil", systemImage: "trash")
                                    }
                                }
                            }
                        }
                        .listStyle(.plain)

                        // Sticky Checkout Footer
                        VStack(spacing: 10) {
                            if appState.discountRate > 0 {
                                HStack {
                                    Text("VIP İskonto (%\(Int(appState.discountRate)))")
                                        .font(.caption)
                                        .foregroundColor(ToptanTheme.emerald)
                                    Spacer()
                                    Text("-\(CurrencyFormatter.shared.formatTRY(amount: rawSubtotal - appState.cartTotal))")
                                        .font(.caption.bold())
                                        .foregroundColor(ToptanTheme.emerald)
                                }
                            }
                            HStack {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("Toplam Tutar")
                                        .font(.caption)
                                        .foregroundColor(.secondary)
                                    Text(CurrencyFormatter.shared.formatTRY(amount: appState.cartTotal))
                                        .font(.title3.bold())
                                        .foregroundColor(ToptanTheme.trendyolOrange)
                                }
                                Spacer()
                                Button {
                                    Task {
                                        isSubmitting = true
                                        await appState.checkout()
                                        isSubmitting = false
                                    }
                                } label: {
                                    HStack {
                                        if isSubmitting { ProgressView().tint(.white) }
                                        Text(isSubmitting ? "İşleniyor..." : "Siparişi Onayla")
                                            .fontWeight(.bold)
                                    }
                                    .padding(.horizontal, 24)
                                    .padding(.vertical, 14)
                                    .background(ToptanTheme.trendyolOrange)
                                    .foregroundColor(.white)
                                    .cornerRadius(12)
                                }
                                .disabled(isSubmitting)
                            }
                        }
                        .padding()
                        .background(Color(.systemBackground))
                        .shadow(color: .black.opacity(0.08), radius: 8, y: -2)
                    }
                }
            }
            .navigationTitle("Sepetim (\(appState.cartItems.count))")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                if !appState.cartItems.isEmpty {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button("Temizle", role: .destructive) { appState.clearCart() }
                    }
                }
            }
        }
    }
}
