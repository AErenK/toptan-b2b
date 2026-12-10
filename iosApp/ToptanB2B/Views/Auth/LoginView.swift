import SwiftUI

struct LoginView: View {
    @EnvironmentObject var appState: AppState
    @State private var email = ""
    @State private var password = ""
    @State private var isLoading = false
    @State private var showRegister = false
    @State private var showResetAlert = false
    @State private var resetEmail = ""

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 24) {
                    VStack(spacing: 12) {
                        ZStack {
                            Circle()
                                .fill(ToptanTheme.primaryBlue.opacity(0.15))
                                .frame(width: 76, height: 76)
                            Image(systemName: "storefront.fill")
                                .font(.system(size: 34))
                                .foregroundColor(ToptanTheme.primaryBlue)
                        }
                        Text("Toptan B2B")
                            .font(.largeTitle.bold())
                        Text("İşletmeniz için hızlı toptan sipariş yönetimi")
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                    }
                    .padding(.top, 40)

                    VStack(spacing: 16) {
                        TextField("E-posta adresiniz", text: $email)
                            .keyboardType(.emailAddress)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                            .padding()
                            .background(Color(.secondarySystemBackground))
                            .cornerRadius(14)

                        SecureField("Şifreniz", text: $password)
                            .padding()
                            .background(Color(.secondarySystemBackground))
                            .cornerRadius(14)

                        HStack {
                            Spacer()
                            Button("Şifremi Unuttum") {
                                resetEmail = email
                                showResetAlert = true
                            }
                            .font(.footnote.weight(.semibold))
                            .foregroundColor(ToptanTheme.primaryBlue)
                        }

                        Button {
                            Task {
                                isLoading = true
                                await appState.signIn(email: email, password: password)
                                isLoading = false
                            }
                        } label: {
                            HStack {
                                if isLoading { ProgressView().tint(.white) }
                                Text(isLoading ? "Giriş Yapılıyor..." : "Giriş Yap")
                                    .fontWeight(.bold)
                            }
                            .frame(maxWidth: .infinity)
                            .padding()
                            .background(ToptanTheme.primaryBlue)
                            .foregroundColor(.white)
                            .cornerRadius(14)
                        }
                        .disabled(isLoading || email.isEmpty || password.isEmpty)
                    }

                    HStack(spacing: 4) {
                        Text("Henüz hesabınız yok mu?")
                            .foregroundColor(.secondary)
                        Button("Kayıt Ol") { showRegister = true }
                            .fontWeight(.bold)
                            .foregroundColor(ToptanTheme.primaryBlue)
                    }
                    .font(.subheadline)
                }
                .padding(24)
            }
            .navigationDestination(isPresented: $showRegister) {
                RegisterView()
            }
            .alert("Şifre Sıfırlama", isPresented: $showResetAlert) {
                TextField("E-posta adresiniz", text: $resetEmail)
                Button("Gönder") {
                    Task {
                        do {
                            try await FirebaseService.shared.resetPassword(email: resetEmail)
                            appState.alertMessage = "Şifre sıfırlama bağlantısı e-posta adresinize gönderildi."
                        } catch {
                            appState.alertMessage = error.localizedDescription
                        }
                    }
                }
                Button("İptal", role: .cancel) {}
            } message: {
                Text("Kayıtlı e-posta adresinize sıfırlama bağlantısı gönderilecektir.")
            }
        }
    }
}
