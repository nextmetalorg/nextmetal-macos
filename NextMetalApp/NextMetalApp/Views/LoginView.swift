//
//  LoginView.swift
//  NextMetalApp
//
import SwiftUI

struct LoginView: View {

    // MARK: – State & DI
    @ObservedObject var vm: AuthViewModel
    @State private var email:    String
    @State private var password: String = ""

    @FocusState private var field: Field?
    private enum Field { case email, password }
    
    init(vm: AuthViewModel) {
        self.vm  = vm
        _email   = State(initialValue: vm.cachedEmail)   // read-only getter
    }

    // MARK: – UI
    var body: some View {
        VStack(spacing: 24) {

            Text("NEXTMETAL.NODE")
                .font(Orbitron.mono(size: 22, weight: .bold))
                .foregroundColor(.cyberYellow)
                .neon()

            // ── credentials ─────────────────────────────────────────────
            Group {
                TextField("E-MAIL",    text: $email)
                    .focused($field, equals: .email)
                    .submitLabel(.next)
                    .onSubmit { field = .password }
                SecureField("PASSWORD", text: $password)
                    .focused($field, equals: .password)
                    .submitLabel(.go)
                    .onSubmit { login() }
            }
            .textFieldStyle(.plain)
            .padding(12)
            .background(Color.cyberGrid.opacity(0.25))
            .cornerRadius(4)
            .font(Orbitron.mono(size: 13))

            // ── remember toggle ─────────────────────────────────────────
            Toggle("REMEMBER ME", isOn: $vm.remember)
#if os(macOS)
                .toggleStyle(.checkbox)
#else
                .toggleStyle(.switch)
#endif
                .font(Orbitron.mono(size: 11))
                .tint(.cyberCyan)
                .frame(maxWidth: .infinity, alignment: .leading)

            // ── action button ───────────────────────────────────────────
            Button("ACCESS") {
                login()
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)

            // ── error banner ────────────────────────────────────────────
            if let err = vm.errorMessage {
                Text(err)
                    .font(Orbitron.mono(size: 11))
                    .foregroundColor(.cyberRed)
            }
        }
        .padding(40)
        .frame(width: 360)
        .foregroundColor(.white)
        .onAppear {
            if email.isEmpty { field = .email }
            else             { field = .password }
        }
    }
    private func login() {
        vm.login(email: email, password: password)
    }
}

//// MARK: – Preview
//
//#Preview {
//    LoginView(vm: AuthViewModel())
//        .background(Color.cyberBg)
//}
