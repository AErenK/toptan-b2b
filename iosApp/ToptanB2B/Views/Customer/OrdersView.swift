import SwiftUI
import Shared
import UIKit

struct OrdersView: View {
    @EnvironmentObject var appState: AppState
    let onNavigateToCart: () -> Void
    @State private var shareUrl: URL?

    var body: some View {
        NavigationStack {
            Group {
                if appState.customerOrders.isEmpty {
                    ContentUnavailableView(
                        "Henüz Sipariş Yok",
                        systemImage: "shippingbox",
                        description: Text("Verdiğiniz siparişler ve kargo durumları burada görünecektir.")
                    )
                } else {
                    List(appState.customerOrders, id: \.siparisId) { order in
                        VStack(alignment: .leading, spacing: 12) {
                            HStack {
                                Text("#\(order.siparisId.prefix(8).uppercased())")
                                    .font(.caption.bold())
                                    .foregroundColor(.secondary)
                                Spacer()
                                OrderStatusBadge(status: order.status)
                            }

                            Text(order.siparisOzeti)
                                .font(.subheadline.weight(.medium))

                            OrderTimelineView(status: order.status)

                            HStack {
                                Text(CurrencyFormatter.shared.formatTRY(amount: order.toplamTutar))
                                    .font(.headline)
                                    .foregroundColor(ToptanTheme.trendyolOrange)
                                Spacer()

                                Button {
                                    if let url = InvoicePdfGenerator.generate(order: order) {
                                        shareUrl = url
                                    }
                                } label: {
                                    Label("PDF", systemImage: "doc.richtext")
                                        .font(.caption.bold())
                                        .padding(.horizontal, 10)
                                        .padding(.vertical, 6)
                                        .background(Color(.tertiarySystemFill))
                                        .foregroundColor(.primary)
                                        .cornerRadius(8)
                                }
                                .buttonStyle(.plain)

                                Button {
                                    Task {
                                        if await appState.reorder(order) {
                                            onNavigateToCart()
                                        }
                                    }
                                } label: {
                                    Label("Tekrarla", systemImage: "arrow.counterclockwise")
                                        .font(.caption.bold())
                                        .padding(.horizontal, 10)
                                        .padding(.vertical, 6)
                                        .background(ToptanTheme.trendyolOrangeSoft)
                                        .foregroundColor(ToptanTheme.trendyolOrangeDark)
                                        .cornerRadius(8)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(.vertical, 6)
                    }
                    .listStyle(.plain)
                }
            }
            .navigationTitle("Siparişlerim")
            .navigationBarTitleDisplayMode(.inline)
            .sheet(isPresented: Binding(
                get: { shareUrl != nil },
                set: { if !$0 { shareUrl = nil } }
            )) {
                if let url = shareUrl {
                    ActivityViewController(activityItems: [url])
                }
            }
        }
    }
}

struct ActivityViewController: UIViewControllerRepresentable {
    let activityItems: [Any]

    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: activityItems, applicationActivities: nil)
    }

    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}

struct OrderStatusBadge: View {
    let status: OrderStatus

    var color: Color {
        switch status {
        case .preparing: return ToptanTheme.trendyolOrange
        case .shipped: return Color(hex: 0x3B82F6)
        case .delivered: return ToptanTheme.emerald
        case .cancelled: return ToptanTheme.dangerRed
        default: return .secondary
        }
    }

    var body: some View {
        Text(status.raw)
            .font(.caption2.bold())
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(color.opacity(0.15))
            .foregroundColor(color)
            .cornerRadius(8)
    }
}

struct OrderTimelineView: View {
    let status: OrderStatus

    var body: some View {
        if status == .cancelled {
            Text("Bu sipariş iptal edildi ve tutar cari hesabınıza iade edildi.")
                .font(.caption)
                .foregroundColor(ToptanTheme.dangerRed)
        } else {
            HStack(spacing: 6) {
                stepDot(title: "Hazırlanıyor", active: true)
                Rectangle().fill(status == .shipped || status == .delivered ? ToptanTheme.trendyolOrange : Color.gray.opacity(0.3)).frame(height: 2)
                stepDot(title: "Yola Çıktı", active: status == .shipped || status == .delivered)
                Rectangle().fill(status == .delivered ? ToptanTheme.emerald : Color.gray.opacity(0.3)).frame(height: 2)
                stepDot(title: "Teslim", active: status == .delivered)
            }
            .padding(.vertical, 4)
        }
    }

    private func stepDot(title: String, active: Bool) -> some View {
        VStack(spacing: 4) {
            Circle()
                .fill(active ? ToptanTheme.trendyolOrange : Color.gray.opacity(0.3))
                .frame(width: 10, height: 10)
            Text(title)
                .font(.caption2)
                .foregroundColor(active ? .primary : .secondary)
        }
    }
}

enum InvoicePdfGenerator {
    static func generate(order: SharedSiparis) -> URL? {
        let pageRect = CGRect(x: 0, y: 0, width: 595, height: 842)
        let renderer = UIGraphicsPDFRenderer(bounds: pageRect)
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("Fatura_\(order.siparisId.prefix(8)).pdf")
        do {
            try renderer.writePDF(to: url) { ctx in
                ctx.beginPage()
                let titleAttrs: [NSAttributedString.Key: Any] = [.font: UIFont.boldSystemFont(ofSize: 22)]
                let bodyAttrs: [NSAttributedString.Key: Any] = [.font: UIFont.systemFont(ofSize: 13)]
                "TOPTAN B2B - SİPARİŞ FİŞİ".draw(at: CGPoint(x: 40, y: 40), withAttributes: titleAttrs)
                let details = """
                Sipariş No: \(order.siparisId)
                Şirket: \(order.sirketUnvani)
                Yetkili: \(order.yetkiliKisi) (\(order.telefon))
                Vergi Dairesi / No: \(order.vergiDairesi) / \(order.vergiNo)
                Adres: \(order.teslimatAdresi)
                Durum: \(order.durum)

                Sipariş Kalemleri:
                \(order.siparisOzeti)

                Toplam Tutar: \(CurrencyFormatter.shared.formatTRY(amount: order.toplamTutar))
                """
                details.draw(in: CGRect(x: 40, y: 90, width: 515, height: 680), withAttributes: bodyAttrs)
            }
            return url
        } catch {
            return nil
        }
    }
}
