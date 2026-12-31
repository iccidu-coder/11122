import SwiftUI

struct SettingsView: View {
    @EnvironmentObject var model: AppModel
    @Environment(\.dismiss) private var dismiss

    private var version: String {
        (Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String) ?? "1.0.0"
    }

    var body: some View {
        NavigationStack {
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

                Section("关于") {
                    Text("非官方工具，仅用于控制本人车辆。\n\n协议来自开源社区对长城汽车官方 APP 的实现（chaosl1996/gwm_cn_ha、moryoav/ha-gwm-ev），云端接口随时可能变更，若失效请关注上游更新。\n\n登录 token 仅保存在本机 Keychain，不经过任何第三方服务器。\n\n建议使用与官方 APP 不同的专用小号，否则可能互相顶号。\n\n所有远控请仅在停车、安全的环境下操作，车辆实际状态以官方 APP 为准。")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                    LabeledContent("版本", value: version)
                }
            }
            .navigationTitle("设置")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("完成") { dismiss() }
                }
            }
        }
    }
}
