import SwiftUI
import UIKit

/// 设置页（可被导航栈推入；也可由 SettingsView 包成弹层）
struct SettingsPage: View {
    @EnvironmentObject var model: AppModel
    @Environment(\.dismiss) private var dismiss
    @State private var credentialInput: String = ""

    private var version: String {
        (Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String) ?? "1.0.0"
    }

    private var lookText: String {
        model.plate.isEmpty ? model.paint.name : "\(model.paint.name) · \(model.plate)"
    }

    var body: some View {
        List {
            Section("车辆") {
                if let v = model.selectedVehicle {
                    LabeledContent("名称", value: v.displayName)
                    LabeledContent("VIN", value: maskedVin(v.vin))
                    LabeledContent("平台", value: model.platform.displayName)
                    let summary = v.summary
                    if !summary.isEmpty {
                        LabeledContent("车型", value: summary)
                    }
                }
                if model.vehicles.count > 1 {
                    Menu {
                        ForEach(model.vehicles) { v in
                            Button(v.displayName) {
                                model.selectVehicle(v)
                            }
                        }
                    } label: {
                        LabeledContent("切换车辆", value: "共 \(model.vehicles.count) 辆")
                    }
                }
            }

            Section("车辆外观") {
                NavigationLink {
                    VehicleLookPage()
                } label: {
                    LabeledContent("车身颜色 / 车牌号", value: lookText)
                }
            }

            Section("车控凭证（安防密码）") {
                if model.platform.usesBeanTech {
                    SecureField("粘贴车控凭证（64 位 base64）", text: $credentialInput)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    if !credentialInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                        let formatOK = SessionStore.normalizeBeanTechCredential(credentialInput) != nil
                        Text(formatOK ? "格式正确（64 位编码凭证）" : "格式不对：需要 64 位编码凭证，不是 6 位车控密码")
                            .font(.caption2)
                            .foregroundStyle(formatOK ? Pal.mintDeep : Pal.red)
                    }
                    HStack {
                        Button("保存凭证") {
                            if let cred = SessionStore.normalizeBeanTechCredential(credentialInput) {
                                model.setBeanTechCredential(cred)
                                credentialInput = model.beanTechCredential ?? ""
                            }
                        }
                        .disabled(SessionStore.normalizeBeanTechCredential(credentialInput) == nil)
                        Spacer()
                        if model.hasBeanTechCredential {
                            Button("清除", role: .destructive) {
                                credentialInput = ""
                                model.setBeanTechCredential("")
                            }
                        }
                    }
                    LabeledContent("状态", value: model.hasBeanTechCredential ? "已配置" : "未配置")
                    Text("哈弗 H6 等 BeanTech 车型下发锁车、空调、启动等指令时，云端要求携带安防凭证，否则报 550002「操作类型不能为空」（鸣笛/闪灯不受影响）。凭证由 6 位车控密码（哈弗智家 APP 里的安全码）离线编码得到，本机只保存凭证、不保存密码本身；修改车控密码后需重新生成并填写。")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                } else {
                    Text("当前平台（\(model.platform.displayName)）不使用车控凭证，无需填写。")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }

            Section("账号") {
                LabeledContent("手机号", value: maskedPhone(model.session?.phone ?? ""))
                Button("立即刷新车况") {
                    Task { await model.refreshStatus() }
                }
                Button("退出登录", role: .destructive) {
                    model.logout()
                    dismiss()
                }
            }

            Section("高级") {
                NavigationLink {
                    RawStatusPage(text: model.rawStatusText ?? "暂无车况数据")
                } label: {
                    LabeledContent("原始车况 JSON", value: model.rawStatusText == nil ? "暂无" : "查看")
                }
                .disabled(model.rawStatusText == nil)
                if !model.commandHistory.isEmpty {
                    Button("清空操作记录（\(model.commandHistory.count) 条）", role: .destructive) {
                        model.clearHistory()
                    }
                }
            }

            Section("关于") {
                Text("非官方工具，仅用于控制本人车辆。\n\n协议来自开源社区对长城汽车官方 APP 的实现（chaosl1996/gwm_cn_ha、moryoav/ha-gwm-ev），云端接口随时可能变更，若失效请关注上游更新。\n\n登录 token 仅保存在本机 Keychain，不经过任何第三方服务器。\n\n建议使用与官方 APP 不同的专用小号，否则可能互相顶号。\n\n所有远控请仅在停车、安全的环境下操作，车辆实际状态以官方 APP 为准。")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                LabeledContent("版本", value: version)
            }
        }
        .scrollContentBackground(.hidden)
        .background(Pal.bg.ignoresSafeArea())
        .navigationTitle("设置")
        .navigationBarTitleDisplayMode(.inline)
        .tint(Pal.mintDeep)
        .onAppear {
            credentialInput = model.beanTechCredential ?? ""
        }
    }
}

/// 以弹层方式打开设置（车况页 / 远控页的齿轮按钮）
struct SettingsView: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            SettingsPage()
                .toolbar {
                    ToolbarItem(placement: .navigationBarTrailing) {
                        Button("完成") { dismiss() }
                    }
                }
        }
    }
}

/// 原始车况 JSON（可推入导航栈，也可包成弹层）
struct RawStatusPage: View {
    let text: String
    @State private var copied = false

    var body: some View {
        ScrollView {
            Text(text)
                .font(.system(size: 11, design: .monospaced))
                .textSelection(.enabled)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(14)
        }
        .background(Pal.bg.ignoresSafeArea())
        .navigationTitle("原始车况 JSON")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                Button(copied ? "已复制" : "复制") {
                    UIPasteboard.general.string = text
                    copied = true
                }
            }
        }
    }
}

/// 弹层版原始车况（保留给需要 sheet 的入口）
struct RawStatusSheet: View {
    @Environment(\.dismiss) private var dismiss
    let text: String

    var body: some View {
        NavigationStack {
            RawStatusPage(text: text)
                .toolbar {
                    ToolbarItem(placement: .navigationBarLeading) {
                        Button("完成") { dismiss() }
                    }
                }
        }
    }
}
