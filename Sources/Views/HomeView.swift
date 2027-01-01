import SwiftUI

struct HomeView: View {
    @EnvironmentObject var model: AppModel
    @State private var showSettings = false
    @State private var pendingSpec: CommandSpec?

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 14) {
                    HeaderCard()
                    if let err = model.statusError, !err.isEmpty {
                        ErrorBanner(text: err)
                    }
                    if let st = model.status, !st.warnings.isEmpty {
                        WarningsBanner(items: st.warnings)
                    }
                    LockSection { spec in request(spec) }
                    if model.isSending {
                        SendingBanner()
                    }
                    StatusSection()
                    ControlSections { spec in request(spec) }
                    RecentOpsCard()
                }
                .padding(.horizontal, 16)
                .padding(.top, 6)
                .padding(.bottom, 36)
            }
            .background(Color(uiColor: .systemGroupedBackground))
            .navigationTitle("")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItemGroup(placement: .navigationBarTrailing) {
                    if model.vehicles.count > 1 {
                        Menu {
                            ForEach(model.vehicles) { v in
                                Button {
                                    model.selectVehicle(v)
                                    Task { await model.refreshStatus() }
                                } label: {
                                    Label(v.displayName, systemImage: v.vin == model.selectedVin ? "checkmark.circle.fill" : "car.fill")
                                }
                            }
                        } label: {
                            Image(systemName: "car.2.fill")
                        }
                    }
                    Button {
                        showSettings = true
                    } label: {
                        Image(systemName: "gearshape.fill")
                    }
                }
            }
            .refreshable {
                await model.refreshStatus()
            }
            .sheet(isPresented: $showSettings) {
                SettingsView()
            }
            .overlay(alignment: .bottom) {
                ToastView(text: model.toast)
            }
            .task {
                await model.onHomeAppeared()
                while !Task.isCancelled {
                    try? await Task.sleep(nanoseconds: 60_000_000_000)
                    await model.refreshStatus()
                }
            }
            .confirmationDialog(
                pendingSpec?.confirmMessage ?? "",
                isPresented: Binding(
                    get: { pendingSpec != nil },
                    set: { if !$0 { pendingSpec = nil } }
                ),
                titleVisibility: .visible
            ) {
                if let spec = pendingSpec {
                    Button(spec.title, role: .destructive) {
                        pendingSpec = nil
                        Task { await model.send(spec) }
                    }
                }
                Button("取消", role: .cancel) {
                    pendingSpec = nil
                }
            }
        }
    }

    private func request(_ spec: CommandSpec) {
        if spec.confirmMessage != nil {
            pendingSpec = spec
        } else {
            Task { await model.send(spec) }
        }
    }
}

struct ErrorBanner: View {
    let text: String

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: "exclamationmark.triangle.fill")
            Text(text)
                .font(.footnote)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .foregroundStyle(Theme.orange)
        .padding(12)
        .background(Theme.orange.opacity(0.12))
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
    }
}

/// 车况异常提醒（车门/车窗未关、胎压异常、油量偏低等）
struct WarningsBanner: View {
    let items: [String]

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.subheadline)
                .padding(.top, 1)
            VStack(alignment: .leading, spacing: 2) {
                Text("车辆提醒")
                    .font(.caption.weight(.semibold))
                Text(items.joined(separator: " · "))
                    .font(.footnote)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .foregroundStyle(Theme.red)
        .padding(12)
        .background(Theme.red.opacity(0.08))
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
    }
}

/// 指令发送中的提示条
struct SendingBanner: View {
    var body: some View {
        HStack(spacing: 8) {
            ProgressView()
                .scaleEffect(0.85)
            Text("正在发送指令，请稍候…")
                .font(.footnote.weight(.medium))
                .foregroundStyle(.secondary)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(Theme.blue.opacity(0.08))
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
    }
}

/// 顶部主卡片：车型 + 车锁/引擎/空调状态 + 刷新
struct HeaderCard: View {
    @EnvironmentObject var model: AppModel

    private var updateText: String {
        guard let d = model.lastUpdated else { return "尚未更新" }
        let f = DateFormatter()
        f.dateFormat = "HH:mm:ss"
        return "更新于 \(f.string(from: d))"
    }

    private var lockText: String { model.status?.lockText ?? "未知" }
    private var engineText: String { model.status?.engineText ?? "未知" }
    private var acText: String { model.status?.acText ?? "未知" }

    private var lockIcon: String {
        if model.status?.doorsLocked == false { return "lock.open.fill" }
        return "lock.fill"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top, spacing: 10) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(model.selectedVehicle?.displayName ?? "我的座驾")
                        .font(.title2.bold())
                        .foregroundStyle(Color.white)
                        .lineLimit(2)
                        .minimumScaleFactor(0.7)
                    let summary = model.selectedVehicle?.summary ?? ""
                    if !summary.isEmpty {
                        Text(summary)
                            .font(.caption)
                            .foregroundStyle(Color.white.opacity(0.78))
                            .lineLimit(2)
                    }
                }
                Spacer(minLength: 8)
                Button {
                    Task { await model.refreshStatus() }
                } label: {
                    ZStack {
                        Circle()
                            .fill(Color.white.opacity(0.18))
                            .frame(width: 40, height: 40)
                        if model.isLoading {
                            ProgressView()
                                .tint(Color.white)
                        } else {
                            Image(systemName: "arrow.clockwise")
                                .font(.system(size: 15, weight: .semibold))
                                .foregroundStyle(Color.white)
                        }
                    }
                }
                .disabled(model.isLoading)
                .buttonStyle(.plain)
            }

            HStack(spacing: 8) {
                heroChip(icon: lockIcon, text: "车锁 \(lockText)")
                heroChip(icon: "power", text: "引擎 \(engineText)")
                heroChip(icon: "snowflake", text: "空调 \(acText)")
            }

            HStack {
                Text("VIN \(maskedVin(model.selectedVehicle?.vin ?? ""))")
                Spacer()
                Text(updateText)
            }
            .font(.caption2)
            .foregroundStyle(Color.white.opacity(0.72))
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            LinearGradient(
                colors: [Color(red: 0.16, green: 0.42, blue: 0.95), Color(red: 0.32, green: 0.28, blue: 0.86)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        )
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .shadow(color: Theme.blue.opacity(0.25), radius: 12, x: 0, y: 6)
    }

    private func heroChip(icon: String, text: String) -> some View {
        HStack(spacing: 4) {
            Image(systemName: icon)
                .font(.caption2)
            Text(text)
                .font(.caption.weight(.medium))
                .lineLimit(1)
                .minimumScaleFactor(0.75)
        }
        .foregroundStyle(Color.white)
        .padding(.horizontal, 9)
        .padding(.vertical, 6)
        .background(Color.white.opacity(0.18))
        .clipShape(Capsule())
    }
}

/// 车门锁大按钮区
struct LockSection: View {
    @EnvironmentObject var model: AppModel
    let onRequest: (CommandSpec) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                IconBadge(systemImage: "car.fill", tint: Theme.blue, size: 28)
                Text("车门")
                    .font(.headline)
                Spacer(minLength: 0)
                if let locked = model.status?.doorsLocked {
                    Pill(text: locked ? "已锁" : "未锁", systemImage: locked ? "lock.fill" : "lock.open.fill", color: locked ? Theme.green : Theme.orange)
                }
            }
            HStack(spacing: 10) {
                ActionButton(
                    title: "锁车",
                    systemImage: "lock.fill",
                    tint: Theme.blue,
                    filled: model.status?.doorsLocked != true,
                    disabled: model.isSending
                ) {
                    onRequest(CarCommands.lock())
                }
                ActionButton(
                    title: "解锁",
                    systemImage: "lock.open.fill",
                    tint: Theme.orange,
                    filled: false,
                    disabled: model.isSending
                ) {
                    onRequest(CarCommands.unlock())
                }
            }
            Text("远控经长城云端转发，发出后车辆执行约需 10~30 秒（车辆深度休眠时更久）。")
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
        .card()
    }
}

/// 首页底部：最近 4 条远控操作
struct RecentOpsCard: View {
    @EnvironmentObject var model: AppModel

    private var entries: [CommandLogEntry] {
        Array(model.commandHistory.prefix(4))
    }

    var body: some View {
        if !entries.isEmpty {
            VStack(alignment: .leading, spacing: 10) {
                SectionHeader(title: "最近操作", systemImage: "clock.arrow.circlepath", trailing: "共 \(model.commandHistory.count) 条")
                VStack(spacing: 12) {
                    ForEach(entries) { entry in
                        row(entry)
                    }
                }
                .card(padding: 14)
            }
        }
    }

    private func row(_ entry: CommandLogEntry) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: entry.success ? "checkmark.circle.fill" : "xmark.octagon.fill")
                .foregroundStyle(entry.success ? Theme.green : Theme.red)
                .font(.subheadline)
                .padding(.top, 1)
            VStack(alignment: .leading, spacing: 2) {
                Text(entry.title)
                    .font(.subheadline.weight(.semibold))
                Text(entry.detail)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 4)
            Text(formatTime(entry.date))
                .font(.caption2)
                .foregroundStyle(.secondary)
                .monospacedDigit()
        }
    }

    private func formatTime(_ date: Date) -> String {
        let f = DateFormatter()
        f.dateFormat = "MM-dd HH:mm"
        return f.string(from: date)
    }
}
