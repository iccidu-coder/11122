import SwiftUI

struct LoginView: View {
    @EnvironmentObject var model: AppModel
    @State private var phone = ""
    @State private var code = ""
    @State private var sending = false
    @State private var logging = false
    @State private var errorText: String?
    @State private var countdown = 0
    @State private var countdownToken = 0

    private var phoneReady: Bool { phone.trimmingCharacters(in: .whitespaces).count >= 11 }
    private var codeReady: Bool { code.trimmingCharacters(in: .whitespaces).count >= 4 }

    var body: some View {
        ZStack {
            LinearGradient(
                colors: [Pal.mint.opacity(0.30), Pal.bg],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea()

            ScrollView {
                VStack(spacing: 26) {
                    VStack(spacing: 10) {
                        Image(systemName: "car.fill")
                            .font(.system(size: 42))
                            .foregroundStyle(Pal.mintDeep)
                        Text("GWM 钥匙")
                            .font(.largeTitle.bold())
                        Text("长城 / 哈弗 中国区远程车控 · iOS 自签版")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                    .padding(.top, 64)

                    VStack(spacing: 12) {
                        TextField("手机号（官方 APP 注册号码）", text: $phone)
                            .keyboardType(.numberPad)
                            .textContentType(.telephoneNumber)
                            .padding(14)
                            .background(Pal.card)
                            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))

                        HStack(spacing: 10) {
                            TextField("短信验证码", text: $code)
                                .keyboardType(.numberPad)
                                .textContentType(.oneTimeCode)
                                .padding(14)
                                .background(Pal.card)
                                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                            Button(action: sendCode) {
                                Text(sending ? "发送中…" : (countdown > 0 ? "\(countdown)s" : "获取验证码"))
                                    .font(.subheadline.weight(.semibold))
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 14)
                                    .background(Pal.mintDeep.opacity(phoneReady && countdown == 0 && !sending ? 0.14 : 0.07))
                                    .foregroundStyle(phoneReady && countdown == 0 && !sending ? Pal.mintDeep : Color.secondary)
                                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                            }
                            .disabled(sending || countdown > 0 || !phoneReady)
                        }

                        Button(action: login) {
                            HStack(spacing: 8) {
                                if logging { ProgressView().tint(.white) }
                                Text(logging ? "登录中…" : "登录并读取车辆")
                            }
                            .font(.headline)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 15)
                            .foregroundStyle(.white)
                            .background(Pal.mintDeep.opacity(logging ? 0.7 : (phoneReady && codeReady ? 1 : 0.35)))
                            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                        }
                        .disabled(logging || !phoneReady || !codeReady)
                    }

                    if let errorText = errorText, !errorText.isEmpty {
                        Text(errorText)
                            .font(.footnote)
                            .foregroundStyle(.red)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 8)
                    }

                    VStack(alignment: .leading, spacing: 6) {
                        Label("说明", systemImage: "info.circle")
                            .font(.footnote.weight(.semibold))
                        Text("协议来自开源项目 gwm_cn_ha 与 ha-gwm-ev 对官方 APP 的实现；登录使用手机号 + 短信验证码，token 仅保存在本机 Keychain，不经过任何第三方。\n\n建议使用专用小号登录，避免与官方 APP 互相顶号。")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(.horizontal, 4)
                }
                .padding(.horizontal, 24)
                .padding(.bottom, 40)
            }
        }
    }

    private func sendCode() {
        errorText = nil
        sending = true
        let p = phone.trimmingCharacters(in: .whitespaces)
        Task {
            do {
                try await model.requestCode(phone: p)
                startCountdown()
            } catch {
                errorText = error.localizedDescription
            }
            sending = false
        }
    }

    private func login() {
        errorText = nil
        logging = true
        let p = phone.trimmingCharacters(in: .whitespaces)
        let c = code.trimmingCharacters(in: .whitespaces)
        Task {
            do {
                try await model.login(phone: p, code: c)
            } catch {
                errorText = error.localizedDescription
                // 验证码失效/错误：清空输入并立刻允许重新获取（只认最新一条短信的验证码）
                if error.localizedDescription.contains("验证码") {
                    code = ""
                    countdownToken += 1
                    countdown = 0
                }
            }
            logging = false
        }
    }

    private func startCountdown() {
        countdown = 60
        countdownToken += 1
        let token = countdownToken
        Task { @MainActor in
            while countdown > 0 && countdownToken == token {
                try? await Task.sleep(nanoseconds: 1_000_000_000)
                if countdownToken != token { break }
                countdown -= 1
            }
        }
    }
}
