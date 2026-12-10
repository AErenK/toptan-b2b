import SwiftUI
import Shared

struct ProfileView: View {
    @EnvironmentObject var appState: AppState
    let onNavigateToOrders: () -> Void

    @State private var showEditSheet = false
    @State private var showLogoutConfirm = false
    @State private var isCompanyExpanded = false

    private var vipSummary: VipSummary {
        VipTierCalculator.shared.calculate(
            availableLimit: appState.customerProfile.cariLimit,
            configuredMaxLimit: KotlinDouble(value: appState.customerProfile.maxCariLimit)
        )
    }

    private var vipColor: Color {
        switch vipSummary.tier {
        case .platinum: return ToptanTheme.platinum
        case .gold: return ToptanTheme.gold
        default: return ToptanTheme.silver
        }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 20) {
                    // VIP Cari Kart
                    VStack(alignment: .leading, spacing: 18) {
                        HStack {
                            Label("\(vipSummary.tier.title) ÜYE", systemImage: "crown.fill")
                                .font(.caption.bold())
                                .foregroundColor(vipColor)
                            Spacer()
                            Image(systemName: "creditcard.fill")
                                .foregroundColor(.white.opacity(0.6))
                        }

                        VStack(alignment: .leading, spacing: 4) {
                            Text("Kullanılabilir Cari Limit")
                                .font(.caption)
                                .foregroundColor(.white.opacity(0.75))
                            Text(CurrencyFormatter.shared.formatTRY(amount: vipSummary.availableLimit))
                                .font(.largeTitle.bold())
                                .foregroundColor(ToptanTheme.emerald)
                        }

                        VStack(spacing: 6) {
                            HStack {
                                Text("Kullanım: \(CurrencyFormatter.shared.formatTRY(amount: vipSummary.usedLimit))")
                                Spacer()
                                Text("%\(vipSummary.usagePercentage)")
                                    .bold()
                            }
                            .font(.caption2)
                            .foregroundColor(.white.opacity(0.7))

                            ProgressView(value: Double(vipSummary.usagePercentage) / 100.0)
                                .tint(vipColor)
                        }
                    }
                    .padding(24)
                    .background(
                        LinearGradient(colors: [ToptanTheme.slateCard, .black], startPoint: .topLeading, endPoint: .bottomTrailing)
                    )
                    .cornerRadius(24)
                    .padding(.horizontal)

                    // Şirket Bilgileri
                    DisclosureGroup("Fatura ve Şirket Bilgileri", isExpanded: $isCompanyExpanded) {
                        VStack(spacing: 8) {
                            infoRow("Şirket Ünvanı", appState.customerProfile.sirketUnvani)
                            infoRow("Yetkili", appState.customerProfile.yetkiliKisi)
                            infoRow("İletişim", appState.customerProfile.telefon)
                            infoRow("Vergi Dairesi", appState.customerProfile.vergiDairesi)
                            infoRow("Vergi No", appState.customerProfile.vergiNo)
                            infoRow("Adres", appState.customerAddress)
                        }
                        .padding(.top, 8)
                    }
                    .padding()
                    .background(Color(.secondarySystemBackground))
                    .cornerRadius(16)
                    .padding(.horizontal)

                    VStack(spacing: 12) {
                        Button { showEditSheet = true } label: {
                            menuRow(icon: "pencil", title: "Profil ve Adresi Düzenle", color: ToptanTheme.purple)
                        }
                        Button { onNavigateToOrders() } label: {
                            menuRow(icon: "bag.fill", title: "Geçmiş Siparişlerim", color: ToptanTheme.primaryBlue)
                        }
                        Button(role: .destructive) { showLogoutConfirm = true } label: {
                            menuRow(icon: "rectangle.portrait.and.arrow.right", title: "Çıkış Yap", color: ToptanTheme.dangerRed)
                        }
                    }
                    .padding(.horizontal)
                }
                .padding(.vertical)
            }
            .navigationTitle("Profilim")
            .sheet(isPresented: $showEditSheet) {
                EditProfileSheet()
            }
            .alert("Çıkış Yap", isPresented: $showLogoutConfirm) {
                Button("Evet, Çıkış Yap", role: .destructive) { appState.signOut() }
                Button("İptal", role: .cancel) {}
            } message: {
                Text("Hesabınızdan çıkış yapmak istediğinize emin misiniz?")
            }
        }
    }

    private func infoRow(_ label: String, _ value: String) -> some View {
        HStack {
            Text(label).font(.caption).foregroundColor(.secondary)
            Spacer()
            Text(value).font(.caption.bold())
        }
    }

    private func menuRow(icon: String, title: String, color: Color) -> some View {
        HStack(spacing: 14) {
            Circle()
                .fill(color.opacity(0.15))
                .frame(width: 40, height: 40)
                .overlay { Image(systemName: icon).foregroundColor(color) }
            Text(title)
                .font(.subheadline.bold())
                .foregroundColor(.primary)
            Spacer()
            Image(systemName: "chevron.right")
                .foregroundColor(.secondary)
        }
        .padding()
        .background(Color(.secondarySystemBackground))
        .cornerRadius(16)
    }
}

struct EditProfileSheet: View {
    @EnvironmentObject var appState: AppState
    @Environment(\.dismiss) private var dismiss

    @State private var sirketUnvani = ""
    @State private var yetkiliKisi = ""
    @State private var telefon = ""
    @State private var vergiDairesi = ""
    @State private var vergiNo = ""
    @State private var adres = ""

    var body: some View {
        NavigationStack {
            Form {
                TextField("Şirket Ünvanı", text: $sirketUnvani)
                TextField("Yetkili Kisi", text: $yetkiliKisi)
                TextField("Telefon", text: $telefon)
                TextField("Vergi Dairesi", text: $vergiDairesi)
                TextField("Vergi No", text: $vergiNo)
                TextField("Teslimat Adresi", text: $adres, axis: .vertical)
            }
            .navigationTitle("Profili Düzenle")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("İptal") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Kaydet") {
                        Task {
                            await appState.updateCustomerProfile(
                                sirketUnvani: sirketUnvani,
                                yetkiliKisi: yetkiliKisi,
                                telefon: telefon,
                                vergiDairesi: vergiDairesi,
                                vergiNo: vergiNo,
                                adres: adres
                            )
                            dismiss()
                        }
                    }
                }
            }
            .onAppear {
                sirketUnvani = appState.customerProfile.sirketUnvani
                yetkiliKisi = appState.customerProfile.yetkiliKisi
                telefon = appState.customerProfile.telefon
                vergiDairesi = appState.customerProfile.vergiDairesi
                vergiNo = appState.customerProfile.vergiNo
                adres = appState.customerAddress
            }
        }
    }
}
