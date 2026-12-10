import SwiftUI
import Shared

struct WholesalerOrdersView: View {
    @EnvironmentObject var appState: AppState
    @State private var orderToCancel: SharedSiparis?

    var body: some View {
        List(appState.wholesalerOrders, id: \.siparisId) { order in
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text(order.sirketUnvani)
                        .font(.headline)
                    Spacer()
                    OrderStatusBadge(status: order.status)
                }

                Text(order.siparisOzeti)
                    .font(.subheadline)
                    .foregroundColor(.secondary)

                Text("Toplam: \(CurrencyFormatter.shared.formatTRY(amount: order.toplamTutar))")
                    .font(.subheadline.bold())
                    .foregroundColor(ToptanTheme.emerald)

                if order.status != .cancelled && order.status != .delivered {
                    HStack(spacing: 8) {
                        if order.status == .preparing {
                            Button("Yola Çıktı") {
                                Task { await appState.updateOrderStatus(orderId: order.siparisId, status: .shipped) }
                            }
                            .buttonStyle(.borderedProminent)
                            .tint(ToptanTheme.primaryBlue)
                        }
                        if order.status == .shipped {
                            Button("Teslim Edildi") {
                                Task { await appState.updateOrderStatus(orderId: order.siparisId, status: .delivered) }
                            }
                            .buttonStyle(.borderedProminent)
                            .tint(ToptanTheme.emerald)
                        }
                        Spacer()
                        Button("İptal & İade", role: .destructive) {
                            orderToCancel = order
                        }
                        .buttonStyle(.bordered)
                    }
                    .font(.caption.bold())
                }
            }
            .padding(.vertical, 6)
        }
        .listStyle(.plain)
        .navigationTitle("Gelen Siparişler")
        .alert("Siparişi İptal Et", isPresented: Binding(
            get: { orderToCancel != nil },
            set: { if !$0 { orderToCancel = nil } }
        )) {
            Button("İptal Et ve İade Yap", role: .destructive) {
                if let order = orderToCancel {
                    Task { await appState.cancelAndRefundOrder(order) }
                }
                orderToCancel = nil
            }
            Button("Vazgeç", role: .cancel) { orderToCancel = nil }
        } message: {
            Text("Sipariş tutarı müşterinin cari limitine ve ürün stokları kataloğa geri eklenecektir.")
        }
    }
}
