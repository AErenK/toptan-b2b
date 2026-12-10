import SwiftUI
import Shared

struct WholesalerHomeView: View {
    @EnvironmentObject var appState: AppState
    @State private var showSettingsAlert = false
    @State private var minLimitInput = ""

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 20) {
                    // Header
                    HStack {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Hoş Geldiniz (\(appState.subRole.displayName)),")
                                .font(.subheadline)
                                .foregroundColor(.white.opacity(0.7))
                            Text(appState.userEmail.components(separatedBy: "@").first ?? "Toptancı")
                                .font(.title2.bold())
                                .foregroundColor(.white)
                        }
                        Spacer()
                        if appState.subRole.canEditSettings {
                            Button {
                                minLimitInput = "\(Int(appState.wholesalerMinOrderSetting))"
                                showSettingsAlert = true
                            } label: {
                                Image(systemName: "gearshape.fill")
                                    .foregroundColor(.white)
                                    .padding(10)
                                    .background(Color.white.opacity(0.12))
                                    .clipShape(Circle())
                            }
                        }
                        Button {
                            appState.signOut()
                        } label: {
                            Image(systemName: "rectangle.portrait.and.arrow.right")
                                .foregroundColor(ToptanTheme.dangerRed)
                                .padding(10)
                                .background(Color.white.opacity(0.12))
                                .clipShape(Circle())
                        }
                    }
                    .padding(24)
                    .background(ToptanTheme.navyHeader)
                    .cornerRadius(24)
                    .padding(.horizontal)

                    // Genel Durum Kartı
                    if appState.subRole.canViewRevenue {
                        VStack(alignment: .leading, spacing: 14) {
                            Text("Genel Durum")
                                .font(.caption.bold())
                                .foregroundColor(.secondary)

                            Text(CurrencyFormatter.shared.formatTRY(amount: appState.dashboardStats.totalRevenue))
                                .font(.system(size: 30, weight: .heavy))
                                .foregroundColor(ToptanTheme.emerald)

                            Text("Toplam Teslim Edilen Ciro")
                                .font(.caption2)
                                .foregroundColor(.secondary)

                            Divider()

                            HStack {
                                statItem(icon: "list.bullet.clipboard", title: "Bekleyen", value: "\(appState.dashboardStats.pendingOrderCount)", color: ToptanTheme.amber)
                                Spacer()
                                statItem(icon: "shippingbox.fill", title: "Katalog", value: "\(appState.wholesalerProducts.count)", color: ToptanTheme.primaryBlue)
                            }
                        }
                        .padding(20)
                        .background(Color(.secondarySystemBackground))
                        .cornerRadius(20)
                        .padding(.horizontal)
                    }

                    // Yönetim Paneli
                    VStack(alignment: .leading, spacing: 12) {
                        Text("Yönetim Paneli")
                            .font(.headline)
                            .padding(.horizontal)

                        LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
                            if appState.subRole.canManageOrders {
                                NavigationLink { WholesalerOrdersView() } label: {
                                    gridCard(title: "Siparişler", icon: "list.bullet.rectangle.fill", color: ToptanTheme.primaryBlue)
                                }
                            }
                            if appState.subRole.canManageCustomers {
                                NavigationLink { WholesalerCustomersView() } label: {
                                    gridCard(title: "Müşterilerim", icon: "person.2.fill", color: ToptanTheme.emerald)
                                }
                            }
                            NavigationLink { WholesalerCatalogView() } label: {
                                gridCard(title: "Katalog", icon: "archivebox.fill", color: ToptanTheme.purple)
                            }
                            if appState.subRole.canAddProducts {
                                NavigationLink { AddProductView() } label: {
                                    gridCard(title: "Ürün Ekle", icon: "plus.circle.fill", color: ToptanTheme.amber)
                                }
                            }
                        }
                        .padding(.horizontal)
                    }

                    // Satış Analizleri
                    if appState.subRole == .patron && (!appState.dashboardStats.topProducts.isEmpty || !appState.dashboardStats.topCustomers.isEmpty) {
                        VStack(alignment: .leading, spacing: 12) {
                            Text("Satış Analizleri")
                                .font(.headline)
                                .padding(.horizontal)

                            HStack(alignment: .top, spacing: 12) {
                                VStack(alignment: .leading, spacing: 8) {
                                    Text("Top 3 Ürün")
                                        .font(.caption.bold())
                                        .foregroundColor(ToptanTheme.amber)
                                    ForEach(appState.dashboardStats.topProducts, id: \.urunAdi) { item in
                                        HStack {
                                            Text(item.urunAdi).font(.caption2).lineLimit(1)
                                            Spacer()
                                            Text("\(item.toplamAdet) Ad.").font(.caption2.bold())
                                        }
                                        Divider()
                                    }
                                }
                                .padding()
                                .frame(maxWidth: .infinity)
                                .background(Color(.secondarySystemBackground))
                                .cornerRadius(16)

                                VStack(alignment: .leading, spacing: 8) {
                                    Text("Top 3 Müşteri")
                                        .font(.caption.bold())
                                        .foregroundColor(ToptanTheme.primaryBlue)
                                    ForEach(appState.dashboardStats.topCustomers, id: \.sirketUnvani) { item in
                                        HStack {
                                            Text(item.sirketUnvani).font(.caption2).lineLimit(1)
                                            Spacer()
                                            Text(CurrencyFormatter.shared.formatTRY(amount: item.toplamCiro))
                                                .font(.caption2.bold())
                                                .foregroundColor(ToptanTheme.emerald)
                                        }
                                        Divider()
                                    }
                                }
                                .padding()
                                .frame(maxWidth: .infinity)
                                .background(Color(.secondarySystemBackground))
                                .cornerRadius(16)
                            }
                            .padding(.horizontal)
                        }
                    }
                }
                .padding(.vertical)
            }
            .navigationBarHidden(true)
            .alert("Toptancı Ayarları", isPresented: $showSettingsAlert) {
                TextField("Minimum Sepet Tutarı (₺)", text: $minLimitInput)
                    .keyboardType(.decimalPad)
                Button("Kaydet") {
                    Task {
                        await appState.updateMinOrderSetting(minLimitInput.toLocaleDouble() ?? 0.0)
                    }
                }
                Button("İptal", role: .cancel) {}
            } message: {
                Text("Müşterilerin sepette ulaşmaları gereken minimum tutar.")
            }
        }
    }

    private func statItem(icon: String, title: String, value: String, color: Color) -> some View {
        HStack(spacing: 10) {
            Circle()
                .fill(color.opacity(0.15))
                .frame(width: 38, height: 38)
                .overlay { Image(systemName: icon).foregroundColor(color) }
            VStack(alignment: .leading) {
                Text(value).font(.headline.bold())
                Text(title).font(.caption).foregroundColor(.secondary)
            }
        }
    }

    private func gridCard(title: String, icon: String, color: Color) -> some View {
        VStack(spacing: 10) {
            Circle()
                .fill(color.opacity(0.15))
                .frame(width: 46, height: 46)
                .overlay { Image(systemName: icon).foregroundColor(color).font(.title3) }
            Text(title)
                .font(.subheadline.bold())
                .foregroundColor(.primary)
        }
        .frame(maxWidth: .infinity)
        .frame(height: 110)
        .background(Color(.secondarySystemBackground))
        .cornerRadius(18)
    }
}
