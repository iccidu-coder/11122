import SwiftUI

/// 「我的」页的弹层（合并成单个 sheet(item:)，避免多个 .sheet 修饰符互相抢占）
enum ProfileSheet: String, Identifiable {
    case settings
    case credential
    case raw
    case history
    case look

    var id: String { rawValue }
}

/// 我的
struct ProfileView: View {
    @EnvironmentObject var model: AppModel
    @AppStorage("appearanceMode") private var appearance: Int = 0
    @State private var activeSheet: ProfileSheet?
    @State private var showLogoutConfirm = false

    private var version: String {
        (Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String) ?? "1.0.0"
    }

    private var appearanceText: String {
        if appearance == 1 { return "浅色" }
        if appearance == 2 { return "深色" }
        return "跟随系统"
    }

    private var appearanceIcon: String {
        if appearance == 2 { return "moon.fill" }
        return "sun.max.fill"
    }

    private var lookSummary: String {
        let carPaint = model.paint.name
        return model.plate.isEmpty ? carPaint : "\(carPaint) · \(model.plate)"
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                header
                accountCard
                quickGrid
                menuCard
                footer
            }
            .padding(.horizontal, 16)
            .padding(.top, 6)
            .padding(.bottom, 120)
        }
        .background(Pal.bg.ignoresSafeArea())
        .sheet(item: $activeSheet) { sheet in
            switch sheet {
            case .settings:
                SettingsView()
            case .credential:
                CredentialSheet()
            case .raw:
                RawStatusSheet(text: model.rawStatusText ?? "暂无车况数据")
            case .history:
                HistorySheet()
            case .look:
                VehicleLookSheet()
            }
        }
        .confirmationDialog("退出登录并清除本机会话？", isPresented: $showLogoutConfirm, titleVisibility: .visible) {
            Button("退出登录", role: .destructive) {
                model.logout()
            }
            Button("取消", role: .cancel) { }
        } message: {
            Text("将清除登录 token、车辆缓存与操作记录；车控凭证不受影响。")
        }
    }

    // MARK: 顶部

    private var header: some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 3) {
                Text("PROFILE · 05")
                    .font(.system(size: 10, weight: .semibold))
                    .tracking(1.2)
                    .foregroundStyle(.secondary)
                Text("我的")
                    .font(.system(size: 26, weight: .heavy))
                HStack(spacing: 5) {
                    Circle().fill(Pal.mint).frame(width: 6, height: 6)
                    Text("账号已登录 · 数据保存在本机")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }
            Spacer(minLength: 6)
            HStack(spacing: 8) {
                circleButton(icon: appearanceIcon) {
                    appearance = (appearance + 1) % 3
                }
                circleButton(icon: "gearshape.fill") {
                    activeSheet = .settings
                }
            }
        }
    }

    private func circleButton(icon: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            ZStack {
                Circle().fill(Pal.card).frame(width: 38, height: 38)
                Circle().stroke(Pal.stroke, lineWidth: 1).frame(width: 38, height: 38)
                Image(systemName: icon)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(Color.primary)
            }
        }
        .buttonStyle(.plain)
    }

    // MARK: 账号卡片

    private var accountCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
                IconBadge(systemImage: "person.fill", tint: Pal.mintDeep, size: 46)
                VStack(alignment: .leading, spacing: 3) {
                    Text(model.selectedVehicle?.displayName ?? "我的座驾")
                        .font(.system(size: 20, weight: .heavy))
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                    HStack(spacing: 4) {
                        Image(systemName: "checkmark.shield.fill")
                            .font(.system(size: 10))
                        Text("长城汽车账号 · 已登录")
                            .font(.caption2)
                    }
                    .foregroundStyle(Pal.mintDeep)
                }
                Spacer(minLength: 0)
            }
            Rectangle().fill(Pal.stroke).frame(height: 1)
            HStack {
                HStack(spacing: 5) {
                    Image(systemName: "iphone")
                        .font(.caption)
                    Text(maskedPhone(model.session?.phone ?? ""))
                        .font(.caption)
                }
                .foregroundStyle(.secondary)
                Spacer()
                VStack(alignment: .trailing, spacing: 1) {
                    Text("车控凭证")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                    Text(model.hasBeanTechCredential ? "已配置" : "未配置")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(model.hasBeanTechCredential ? Pal.mintDeep : Pal.amber)
                }
            }
        }
        .card2()
    }

    // MARK: 快捷宫格

    private var quickGrid: some View {
        HStack(spacing: 8) {
            ActionTile(title: "车辆管理", subtitle: model.platform.displayName, icon: "car.fill", tint: Pal.mintDeep) {
                activeSheet = .settings
            }
            ActionTile(title: "车控凭证", subtitle: model.hasBeanTechCredential ? "已配置" : "未配置", icon: "key.fill", tint: model.hasBeanTechCredential ? Pal.mintDeep : Pal.amber) {
                activeSheet = .credential
            }
            ActionTile(title: "原始车况", subtitle: "JSON", icon: "curlybraces", tint: Pal.indigo, disabled: model.rawStatusText == nil) {
                activeSheet = .raw
            }
            ActionTile(title: "操作记录", subtitle: "\(model.commandHistory.count) 条", icon: "clock.arrow.circlepath", tint: Pal.purple) {
                activeSheet = .history
            }
        }
    }

    // MARK: 菜单

    private var menuCard: some View {
        VStack(spacing: 0) {
            menuRow(icon: "sun.max.fill", tint: Pal.amber, title: "外观模式", value: appearanceText) {
                appearance = (appearance + 1) % 3
            }
            divider
            menuRow(icon: "paintpalette.fill", tint: Pal.mintDeep, title: "车辆外观（颜色 / 车牌）", value: lookSummary) {
                activeSheet = .look
            }
            divider
            menuRow(icon: "arrow.clockwise", tint: Pal.blue, title: "刷新车况", value: agoText(model.lastUpdated)) {
                Task { await model.refreshStatus() }
            }
            divider
            menuRow(icon: "key.fill", tint: Pal.mintDeep, title: "车控凭证（安防密码）", value: model.hasBeanTechCredential ? "已配置" : "未配置") {
                activeSheet = .credential
            }
            divider
            menuRow(icon: "doc.text.magnifyingglass", tint: Pal.indigo, title: "原始车况 JSON", value: "调试") {
                activeSheet = .raw
            }
            divider
            menuRow(icon: "info.circle.fill", tint: Pal.purple, title: "关于 GWM 钥匙", value: "v\(version)") {
                activeSheet = .settings
            }
            divider
            Button {
                showLogoutConfirm = true
            } label: {
                HStack(spacing: 10) {
                    IconBadge(systemImage: "rectangle.portrait.and.arrow.right", tint: Pal.red, size: 30)
                    Text("退出登录")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(Pal.red)
                    Spacer()
                }
                .padding(.vertical, 10)
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 4)
        .background(Pal.card)
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).stroke(Pal.stroke, lineWidth: 1))
        .shadow(color: Color.black.opacity(0.05), radius: 12, x: 0, y: 5)
    }

    private var divider: some View {
        Rectangle()
            .fill(Pal.stroke)
            .frame(height: 1)
            .padding(.leading, 40)
    }

    private func menuRow(icon: String, tint: Color, title: String, value: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 10) {
                IconBadge(systemImage: icon, tint: tint, size: 30)
                Text(title)
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(Color.primary)
                Spacer(minLength: 6)
                Text(value)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                Image(systemName: "chevron.right")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(Color.gray.opacity(0.6))
            }
            .padding(.vertical, 10)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private var footer: some View {
        VStack(spacing: 3) {
            Text("数据来自长城汽车云 · 版本 v\(version)")
            Text("界面参考社区设计 · 非官方工具，仅用于控制本人车辆")
        }
        .font(.caption2)
        .foregroundStyle(.secondary)
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity)
        .padding(.top, 4)
    }
}

// MARK: - 车控凭证

struct CredentialSheet: View {
    @EnvironmentObject var model: AppModel
    @Environment(\.dismiss) private var dismiss
    @State private var input = ""

    /// 去掉空白 / 整行输出前缀后是否符合 64 位 base64 凭证格式
    private var normalized: String? {
        SessionStore.normalizeBeanTechCredential(input)
    }

    private var hasInput: Bool {
        !input.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    HStack(spacing: 10) {
                        IconBadge(systemImage: "key.fill", tint: Pal.mintDeep, size: 40)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("BeanTech 车控凭证")
                                .font(.headline)
                            Text(model.platform.usesBeanTech ? "当前车辆平台：BeanTech" : "当前车辆平台：\(model.platform.displayName)")
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        }
                    }
                    Text("哈弗 H6 等 BeanTech 车型下发锁车、空调、启动等指令时，云端要求携带安防凭证，否则会返回 550002「操作类型不能为空」（鸣笛、闪灯不受影响）。\n\n凭证由 6 位车控密码（哈弗智家 APP 里的安全码）离线编码得到，本机只保存凭证、不保存密码本身。修改车控密码后需要重新生成并填写。\n\n注意：这里要粘贴的是编码后的 64 位凭证（encode_pin.py 输出的 `->` 后面那一串），不是 6 位车控密码本身；填成 6 位密码云端会报 551101「安防密码格式错误」。")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                    SecureField("粘贴车控凭证（64 位 base64 字符串）", text: $input)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .font(.system(size: 13, design: .monospaced))
                        .padding(14)
                        .background(Pal.inset)
                        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                    if hasInput {
                        HStack(spacing: 5) {
                            Image(systemName: normalized != nil ? "checkmark.circle.fill" : "xmark.circle.fill")
                            Text(normalized != nil ? "格式正确（64 位编码凭证）" : "格式不对：需要 64 位编码凭证，不是 6 位车控密码")
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .font(.caption)
                        .foregroundStyle(normalized != nil ? Pal.mintDeep : Pal.red)
                    }
                    HStack(spacing: 10) {
                        Button {
                            guard let cred = normalized else { return }
                            model.setBeanTechCredential(cred)
                            input = model.beanTechCredential ?? ""
                        } label: {
                            Text("保存凭证")
                                .font(.footnote.weight(.semibold))
                                .foregroundStyle(Color.white)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 12)
                                .background(normalized == nil ? Color.gray.opacity(0.4) : Pal.mintDeep)
                                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                        }
                        .buttonStyle(.plain)
                        .disabled(normalized == nil)
                        if model.hasBeanTechCredential {
                            Button {
                                input = ""
                                model.setBeanTechCredential("")
                            } label: {
                                Text("清除")
                                    .font(.footnote.weight(.semibold))
                                    .foregroundStyle(Pal.red)
                                    .padding(.horizontal, 16)
                                    .padding(.vertical, 12)
                                    .background(Pal.red.opacity(0.10))
                                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    HStack(spacing: 6) {
                        Image(systemName: model.hasBeanTechCredential ? "checkmark.circle.fill" : "circle.dashed")
                            .foregroundStyle(model.hasBeanTechCredential ? Pal.mintDeep : Color.secondary)
                        Text(model.hasBeanTechCredential ? "当前状态：已配置" : "当前状态：未配置")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                .padding(16)
            }
            .background(Pal.bg.ignoresSafeArea())
            .navigationTitle("车控凭证")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("完成") { dismiss() }
                }
            }
            .onAppear {
                input = model.beanTechCredential ?? ""
            }
        }
    }
}

// MARK: - 操作记录

struct HistorySheet: View {
    @EnvironmentObject var model: AppModel
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                if model.commandHistory.isEmpty {
                    VStack(spacing: 8) {
                        IconBadge(systemImage: "clock.arrow.circlepath", tint: Pal.mintDeep, size: 48)
                        Text("暂无操作记录").font(.footnote).foregroundStyle(.secondary)
                    }
                    .padding(.top, 80)
                } else {
                    VStack(spacing: 12) {
                        ForEach(model.commandHistory) { entry in
                            HStack(alignment: .top, spacing: 10) {
                                Image(systemName: entry.success ? "checkmark.circle.fill" : "xmark.octagon.fill")
                                    .foregroundStyle(entry.success ? Pal.mintDeep : Pal.red)
                                    .font(.subheadline)
                                    .padding(.top, 1)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(entry.title)
                                        .font(.footnote.weight(.semibold))
                                    Text(entry.detail)
                                        .font(.caption2)
                                        .foregroundStyle(.secondary)
                                        .fixedSize(horizontal: false, vertical: true)
                                }
                                Spacer(minLength: 4)
                                Text(formatTime(entry.date))
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                                    .monospacedDigit()
                            }
                            .card2(padding: 14, radius: 18)
                        }
                        if !model.commandHistory.isEmpty {
                            Button("清空全部记录", role: .destructive) {
                                model.clearHistory()
                            }
                            .font(.footnote.weight(.semibold))
                            .padding(.top, 4)
                        }
                    }
                    .padding(16)
                }
            }
            .background(Pal.bg.ignoresSafeArea())
            .navigationTitle("操作记录")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("完成") { dismiss() }
                }
            }
        }
    }

    private func formatTime(_ date: Date) -> String {
        let f = DateFormatter()
        f.dateFormat = "MM-dd HH:mm"
        return f.string(from: date)
    }
}
