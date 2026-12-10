import SwiftUI
import Shared

struct ProductDetailView: View {
    @EnvironmentObject var appState: AppState
    let product: SharedUrun

    private var qtyInCart: Int32 {
        appState.cartQuantity(for: product.id)
    }

    private var outOfStock: Bool {
        product.stok < product.minAlimMiktari
    }

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    ZStack(alignment: .topTrailing) {
                        ProductAsyncImage(urlString: product.gorselUrl)
                            .frame(maxWidth: .infinity)
                            .frame(height: 290)
                            .clipped()
                            .cornerRadius(18)

                        Button {
                            appState.toggleFavorite(product.id)
                        } label: {
                            Image(systemName: appState.favoriteProductIds.contains(product.id) ? "heart.fill" : "heart")
                                .font(.title3)
                                .foregroundColor(appState.favoriteProductIds.contains(product.id) ? ToptanTheme.trendyolOrange : .gray)
                                .padding(10)
                                .background(Color(.systemBackground).opacity(0.92))
                                .clipShape(Circle())
                                .shadow(color: .black.opacity(0.12), radius: 4)
                        }
                        .padding(12)
                    }

                    // Seller Strip
                    HStack(spacing: 8) {
                        Image(systemName: "storefront.fill")
                            .foregroundColor(ToptanTheme.trendyolOrange)
                        Text("Satıcı: \(appState.wholesalerName(for: product.toptanciId))")
                            .font(.subheadline.weight(.semibold))
                        Image(systemName: "checkmark.seal.fill")
                            .font(.caption)
                            .foregroundColor(ToptanTheme.emerald)
                        Spacer()
                        if !product.kategori.isEmpty {
                            Text(product.kategori)
                                .font(.caption.bold())
                                .padding(.horizontal, 8)
                                .padding(.vertical, 4)
                                .background(ToptanTheme.trendyolOrangeSoft)
                                .foregroundColor(ToptanTheme.trendyolOrangeDark)
                                .cornerRadius(6)
                        }
                    }
                    .padding(12)
                    .background(Color(.secondarySystemBackground))
                    .cornerRadius(12)

                    Text(product.ad)
                        .font(.title2.bold())

                    // Stock & Min Quantity Info
                    HStack(spacing: 12) {
                        infoBadge(
                            icon: "cube.box.fill",
                            title: "Stok Durumu",
                            value: "\(product.stok) Adet",
                            color: outOfStock ? ToptanTheme.dangerRed : ToptanTheme.emerald
                        )
                        infoBadge(
                            icon: "cart.fill",
                            title: "Minimum Alım",
                            value: "\(product.minAlimMiktari) Adet",
                            color: ToptanTheme.trendyolOrange
                        )
                    }

                    // Price & VIP Discount Card
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Birim Fiyat")
                            .font(.caption)
                            .foregroundColor(.secondary)

                        if appState.discountRate > 0 {
                            HStack(alignment: .firstTextBaseline, spacing: 8) {
                                Text(CurrencyFormatter.shared.formatTRY(amount: appState.discountedPrice(for: product.fiyat)))
                                    .font(.title.bold())
                                    .foregroundColor(ToptanTheme.trendyolOrange)
                                Text(CurrencyFormatter.shared.formatTRY(amount: product.fiyat))
                                    .font(.subheadline)
                                    .strikethrough()
                                    .foregroundColor(.secondary)
                                Text("%\(Int(appState.discountRate)) VIP")
                                    .font(.caption2.bold())
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 3)
                                    .background(ToptanTheme.emerald.opacity(0.15))
                                    .foregroundColor(ToptanTheme.emerald)
                                    .cornerRadius(6)
                            }
                        } else {
                            Text(CurrencyFormatter.shared.formatTRY(amount: product.fiyat))
                                .font(.title.bold())
                                .foregroundColor(ToptanTheme.trendyolOrange)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding()
                    .background(Color(.secondarySystemBackground))
                    .cornerRadius(14)
                }
                .padding()
            }

            // Sticky Bottom Checkout Bar
            HStack(spacing: 14) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Birim Fiyat")
                        .font(.caption2)
                        .foregroundColor(.secondary)
                    Text(CurrencyFormatter.shared.formatTRY(amount: appState.discountedPrice(for: product.fiyat)))
                        .font(.headline.bold())
                        .foregroundColor(ToptanTheme.trendyolOrange)
                }

                Spacer()

                if qtyInCart > 0 {
                    HStack(spacing: 14) {
                        Button { appState.decrementCartItem(product.id) } label: {
                            Image(systemName: "minus")
                                .font(.headline)
                                .foregroundColor(.white)
                                .frame(width: 36, height: 36)
                        }
                        Text("\(qtyInCart) Adet")
                            .font(.headline.bold())
                            .foregroundColor(.white)
                        Button { appState.incrementCartItem(product.id) } label: {
                            Image(systemName: "plus")
                                .font(.headline)
                                .foregroundColor(.white)
                                .frame(width: 36, height: 36)
                        }
                    }
                    .padding(.horizontal, 12)
                    .frame(height: 48)
                    .background(ToptanTheme.trendyolOrange)
                    .cornerRadius(12)
                } else {
                    Button {
                        appState.addToCart(product)
                    } label: {
                        Label(outOfStock ? "Stok Tükendi" : "Sepete Ekle", systemImage: "cart.badge.plus")
                            .font(.headline)
                            .frame(maxWidth: .infinity)
                            .frame(height: 48)
                            .background(outOfStock ? Color.gray : ToptanTheme.trendyolOrange)
                            .foregroundColor(.white)
                            .cornerRadius(12)
                    }
                    .disabled(outOfStock)
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .background(Color(.systemBackground))
            .shadow(color: .black.opacity(0.08), radius: 8, y: -2)
        }
        .navigationTitle("Ürün Detayı")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func infoBadge(icon: String, title: String, value: String, color: Color) -> some View {
        HStack(spacing: 10) {
            Image(systemName: icon)
                .foregroundColor(color)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.caption2).foregroundColor(.secondary)
                Text(value).font(.subheadline.bold())
            }
            Spacer()
        }
        .padding(12)
        .background(Color(.secondarySystemBackground))
        .cornerRadius(12)
    }
}
