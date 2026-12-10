import SwiftUI
import Shared

struct WholesalerCustomersView: View {
    @EnvironmentObject var appState: AppState
    @State private var selectedCustomer: SharedMusteri?

    var body: some View {
        List(appState.wholesalerCustomers, id: \.uid) { customer in
            Button {
                selectedCustomer = customer
                Task { await appState.fetchCustomerMovements(customerUid: customer.uid) }
            } label: {
                HStack {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(customer.sirketUnvani)
                            .font(.headline)
                            .foregroundColor(.primary)
                        Text("\(customer.yetkiliKisi) • \(customer.telefon)")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                    Spacer()
                    VStack(alignment: .trailing, spacing: 4) {
                        Text(CurrencyFormatter.shared.formatTRY(amount: customer.cariLimit))
                            .font(.subheadline.bold())
                            .foregroundColor(ToptanTheme.emerald)
                        if customer.iskontoOrani > 0 {
                            Text("%\(Int(customer.iskontoOrani)) İskonto")
                                .font(.caption2.bold())
                                .foregroundColor(ToptanTheme.amber)
                        }
                    }
                }
                .padding(.vertical, 4)
            }
        }
        .listStyle(.plain)
        .navigationTitle("Müşterilerim")
        .sheet(item: $selectedCustomer) { customer in
            CustomerDetailSheet(customer: customer)
        }
    }
}

extension SharedMusteri: @retroactive Identifiable {
    public var id: String { uid }
}

struct CustomerDetailSheet: View {
    @EnvironmentObject var appState: AppState
    @Environment(\.dismiss) private var dismiss
    let customer: SharedMusteri

    @State private var limitInput = ""
    @State private var discountInput = ""
    @State private var paymentAmount = ""
    @State private var paymentNote = ""

    private var liveCustomer: SharedMusteri {
        appState.wholesalerCustomers.first(where: { $0.uid == customer.uid }) ?? customer
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Güncel Cari Özeti") {
                    HStack {
                        Text("Kalan Cari Limit")
                        Spacer()
                        Text(CurrencyFormatter.shared.formatTRY(amount: liveCustomer.cariLimit))
                            .bold()
                            .foregroundColor(ToptanTheme.emerald)
                    }
                    HStack {
                        Text("Tanımlı VIP İskonto")
                        Spacer()
                        Text("%\(Int(liveCustomer.iskontoOrani))")
                            .bold()
                            .foregroundColor(ToptanTheme.trendyolOrange)
                    }
                }

                Section("Cari Limit & İskonto") {
                    HStack {
                        TextField("Yeni Limit (₺)", text: $limitInput).keyboardType(.decimalPad)
                        Button("Güncelle") {
                            if let val = limitInput.toLocaleDouble() {
                                Task { await appState.updateCustomerLimit(uid: liveCustomer.uid, newLimit: val) }
                            }
                        }
                    }
                    HStack {
                        TextField("VIP İskonto (%)", text: $discountInput).keyboardType(.decimalPad)
                        Button("Tanımla") {
                            if let val = discountInput.toLocaleDouble() {
                                Task { await appState.updateCustomerDiscount(uid: liveCustomer.uid, discount: val) }
                            }
                        }
                    }
                }

                Section("Tahsilat İşle") {
                    TextField("Tutar (₺)", text: $paymentAmount).keyboardType(.decimalPad)
                    TextField("Açıklama (Nakit / Havale)", text: $paymentNote)
                    Button("Tahsilat Kaydet") {
                        if let val = paymentAmount.toLocaleDouble(), val > 0 {
                            Task {
                                await appState.recordPayment(customerUid: liveCustomer.uid, amount: val, note: paymentNote.isEmpty ? "Tahsilat" : paymentNote)
                                paymentAmount = ""
                                paymentNote = ""
                                await appState.fetchCustomerMovements(customerUid: liveCustomer.uid)
                            }
                        }
                    }
                }

                Section("Cari Hareket Geçmişi") {
                    if appState.customerMovements.isEmpty {
                        Text("Henüz hareket kaydı yok.").foregroundColor(.secondary)
                    } else {
                        ForEach(appState.customerMovements, id: \.islemId) { mov in
                            HStack {
                                VStack(alignment: .leading) {
                                    Text(mov.islemTuru).font(.subheadline.bold())
                                    Text(mov.aciklama).font(.caption).foregroundColor(.secondary)
                                }
                                Spacer()
                                Text(CurrencyFormatter.shared.formatTRY(amount: mov.tutar))
                                    .font(.subheadline.bold())
                                    .foregroundColor(ToptanTheme.emerald)
                            }
                        }
                    }
                }
            }
            .navigationTitle(liveCustomer.sirketUnvani)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Kapat") { dismiss() }
                }
            }
            .onAppear {
                limitInput = "\(Int(liveCustomer.cariLimit))"
                discountInput = "\(Int(liveCustomer.iskontoOrani))"
            }
        }
    }
}
