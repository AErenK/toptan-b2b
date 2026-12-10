import SwiftUI
import Shared

struct RegisterView: View {
    @EnvironmentObject var appState: AppState
    @Environment(\.dismiss) private var dismiss

    @State private var selectedRole: UserRole = .musteri
    @State private var email = ""
    @State private var password = ""
    @State private var sirketUnvani = ""
    @State private var yetkiliKisi = ""
    @State private var telefon = ""
    @State private var vergiDairesi = ""
    @State private var vergiNo = ""
    @State private var adres = ""
    @State private var isLoading = false

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                Picker("Hesap Türü", selection: $selectedRole) {
                    Text("Müşteri (Perakende)").tag(UserRole.musteri)
                    Text("Toptancı (Satıcı)").tag(UserRole.toptanci)
                }
                .pickerStyle(.segmented)

                Group {
                    TextField("Şirket / Dükkan Ünvanı", text: $sirketUnvani)
                    TextField("Yetkili Ad Soyad", text: $yetkiliKisi)
                    TextField("Telefon", text: $telefon)
                        .keyboardType(.phonePad)
                    HStack {
                        TextField("Vergi Dairesi", text: $vergiDairesi)
                        TextField("Vergi No", text: $vergiNo)
                            .keyboardType(.numberPad)
                    }
                    TextField("Teslimat / İşletme Adresi", text: $adres, axis: .vertical)
                        .lineLimit(2...4)
                    TextField("E-posta", text: $email)
                        .keyboardType(.emailAddress)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    SecureField("Şifre (en az 6 karakter)", text: $password)
                }
                .textFieldStyle(.roundedBorder)

                Button {
                    Task {
                        isLoading = true
                        await appState.signUp(
                            email: email,
                            password: password,
                            rol: selectedRole,
                            sirketUnvani: sirketUnvani,
                            vergiDairesi: vergiDairesi,
                            vergiNo: vergiNo,
                            adres: adres,
                            yetkiliKisi: yetkiliKisi,
                            telefon: telefon
                        )
                        isLoading = false
                    }
                } label: {
                    HStack {
                        if isLoading { ProgressView().tint(.white) }
                        Text(isLoading ? "Kaydediliyor..." : "Hesap Oluştur")
                            .fontWeight(.bold)
                    }
                    .frame(maxWidth: .infinity)
                    .padding()
                    .background(ToptanTheme.primaryBlue)
                    .foregroundColor(.white)
                    .cornerRadius(14)
                }
                .disabled(isLoading || email.isEmpty || password.count < 6 || sirketUnvani.isEmpty)
            }
            .padding(20)
        }
        .navigationTitle("Yeni Hesap")
        .navigationBarTitleDisplayMode(.inline)
    }
}
