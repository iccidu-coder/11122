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
                    LockSection { spec in request(spec) }
                    StatusSection()
                    ControlSections { spec in request(spec) }
                }
                .padding(.horizontal, 16)
                .padding(.top, 6)
                .padding(.bottom, 36)
            }
            .background(Color(uiColor: .systemGroupedBackground))
            .navigationTitle(model.selectedVehicle?.displayName ?? "我的车")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button {
                        showSettings = true
                    } label: {
                        Image(systemName: "gearshape")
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
        .foregroundStyle(.orange)
        .padding(12)
        .background(Color.orange.opacity(0.12))
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
    }
}

struct HeaderCard: View {
    @EnvironmentObject var model: AppModel

    private var updateText: String {
        guard let d = model.lastUpdated else { return "尚未更新" }
        let f = DateFormatter()
        f.dateFormat = "HH:mm:ss"
        return "更新于 \(f.string(from: d))"
    }

    private var lockColor: Color {
        switch model.status?.doorsLocked {
        case true: return .green
        case false: return .orange
        default: return .gray
        }
    }

    private var lockIcon: String {
        model.status?.doorsLocked == false ? "lock.open.fill" : "lock.fill"
    }

    private var engineColor: Color {
        model.status?.engineState == "2" ? .green : .secondary
    }

    private var acColor: Color {
        model.status?.airConditioner == true ? .cyan : .secondary
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(model.selectedVehicle?.displayName ?? "我的座驾")
                        .font(.title2.bold())
                    let summary = model.selectedVehicle?.summary ?? ""
                    if !summary.isEmpty {
                        Text(summary)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    if let vin = model.selectedVehicle?.vin {
                        Text("VIN \(maskedVin(vin))")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 6) {
                    if model.isLoading {
                        ProgressView()
                    } else {
                        Button {
                            Task { await model.refreshStatus() }
                        } label: {
                            Image(systemName: "arrow.clockwise")
                                .font(.body.weight(.semibold))
                        }
                    }
                    Text(updateText)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }
            HStack(spacing: 8) {
                Pill(text: "车锁 \(model.status?.lockText ?? "未知")", systemImage: lockIcon, color: lockColor)
                Pill(text: "引擎 \(model.status?.engineText ?? "未知")", systemImage: "power", color: engineColor)
                Pill(text: "空调 \(model.status?.acText ?? "未知")", systemImage: "snowflake", color: acColor)
            }
        }
        .card()
    }
}

/// 车门锁大按钮区
struct LockSection: View {
    @EnvironmentObject var model: AppModel
    let onRequest: (CommandSpec) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label("车门", systemImage: "car.fill")
                .font(.headline)
            HStack(spacing: 10) {
                ActionButton(
                    title: "锁车",
                    systemImage: "lock.fill",
                    tint: .blue,
                    filled: model.status?.doorsLocked != true,
                    disabled: model.isSending
                ) {
                    onRequest(CarCommands.lock())
                }
                ActionButton(
                    title: "解锁",
                    systemImage: "lock.open.fill",
                    tint: .orange,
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
