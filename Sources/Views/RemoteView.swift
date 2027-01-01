import SwiftUI

/// 远控页
struct RemoteView: View {
    @EnvironmentObject var model: AppModel
    @State private var pendingSpec: CommandSpec?
    @State private var showAC = false
    @State private var showSettings = false

    private let four = Array(repeating: GridItem(.flexible(), spacing: 8), count: 4)

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                header
                if model.platform.usesBeanTech && !model.hasBeanTechCredential {
                    credentialBanner
                }
                heroCard
                lockButtons
                if model.platform.usesBeanTech && showAC {
                    acPanel
                }
                comfortSection
                safetySection
                if model.platform.usesBeanTech {
                    winterSection
                }
                noteCard
                footer
            }
            .padding(.horizontal, 16)
            .padding(.top, 6)
            .padding(.bottom, 120)
        }
        .background(Pal.bg.ignoresSafeArea())
        .refreshable {
            await model.refreshStatus()
        }
        .sheet(isPresented: $showSettings) {
            SettingsView()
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

    // MARK: 顶部

    private var header: some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 3) {
                Text("REMOTE · 02")
                    .font(.system(size: 10, weight: .semibold))
                    .tracking(1.2)
                    .foregroundStyle(.secondary)
                Text("远控")
                    .font(.system(size: 26, weight: .heavy))
                HStack(spacing: 5) {
                    Circle().fill(Pal.mint).frame(width: 6, height: 6)
                    Text("云端加密通道 · 指令二次确认")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }
            Spacer(minLength: 6)
            VStack(alignment: .trailing, spacing: 6) {
                Pill(text: "安全连接", systemImage: "checkmark.shield.fill", color: Pal.mintDeep)
                if model.isSending {
                    HStack(spacing: 4) {
                        ProgressView().scaleEffect(0.6)
                        Text("发送中…").font(.caption2).foregroundStyle(.secondary)
                    }
                }
            }
        }
    }

    private var credentialBanner: some View {
        HStack(spacing: 8) {
            Image(systemName: "key.fill")
                .font(.subheadline)
                .foregroundStyle(Pal.amber)
            VStack(alignment: .leading, spacing: 2) {
                Text("尚未配置车控凭证")
                    .font(.footnote.weight(.semibold))
                Text("哈弗 H6 等车型的锁车、空调、启动等指令需要它，否则云端会返回 550002。")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 4)
            Button("去配置") {
                showSettings = true
            }
            .font(.caption.weight(.semibold))
            .foregroundStyle(Pal.mintDeep)
        }
        .padding(12)
        .background(Pal.amber.opacity(0.10))
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    // MARK: 主卡片

    private var locked: Bool? { model.status?.doorsLocked }

    private var heroCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            ZStack {
                Ellipse()
                    .fill(Pal.mint.opacity(0.10))
                    .frame(width: 230, height: 80)
                    .blur(radius: 12)
                CarArtView(paint: model.paint)
                    .frame(height: 116)
            }
            .frame(maxWidth: .infinity)
            .frame(height: 122)

            HStack(alignment: .center, spacing: 8) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(model.selectedVehicle?.displayName ?? "我的座驾")
                        .font(.system(size: 17, weight: .bold))
                        .lineLimit(1)
                    HStack(spacing: 6) {
                        if !model.plate.isEmpty {
                            PlateBadge(text: model.plate)
                        }
                        Text(maskedVin(model.selectedVehicle?.vin ?? ""))
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                }
                Spacer(minLength: 4)
                Pill(text: statusChipText, systemImage: statusChipIcon, color: statusChipColor)
            }

            HStack(spacing: 6) {
                Pill(text: "车窗 \(windowsText)", systemImage: "rectangle.grid.2x2.fill", color: anyWindowOpen ? Pal.amber : Pal.mintDeep)
                Pill(text: "天窗 \(sunroofText)", systemImage: "square.dashed", color: model.status?.sunroof == true ? Pal.amber : Pal.mintDeep)
                Spacer(minLength: 0)
            }
        }
        .card2(padding: 16)
    }

    private var statusChipText: String {
        if locked == true { return "已闭锁" }
        if locked == false { return "未锁" }
        return "状态未知"
    }

    private var statusChipIcon: String {
        locked == true ? "lock.fill" : "lock.open.fill"
    }

    private var statusChipColor: Color {
        locked == true ? Pal.mintDeep : Pal.amber
    }

    private var anyWindowOpen: Bool {
        guard let st = model.status else { return false }
        return st.windowFrontLeft == true || st.windowFrontRight == true || st.windowRearLeft == true || st.windowRearRight == true
    }

    private var windowsText: String {
        guard let st = model.status else { return "未知" }
        if st.windowFrontLeft == nil { return "未知" }
        return anyWindowOpen ? "未关" : "全关"
    }

    private var sunroofText: String {
        guard let st = model.status, let sky = st.sunroof else { return "未知" }
        return sky ? "未关" : "已关"
    }

    // MARK: 闭锁 / 解锁

    private var lockButtons: some View {
        HStack(spacing: 10) {
            BigActionButton(
                title: "闭锁",
                subtitle: locked == true ? "当前已闭锁" : "点击闭锁车门",
                icon: "lock.fill",
                tint: Pal.mintDeep,
                highlighted: locked == false,
                disabled: model.isSending
            ) {
                request(CarCommands.lock())
            }
            BigActionButton(
                title: "解锁",
                subtitle: "一键解锁车门",
                icon: "lock.open.fill",
                tint: Pal.amber,
                highlighted: locked == true,
                disabled: model.isSending
            ) {
                request(CarCommands.unlock())
            }
        }
    }

    // MARK: 空调面板

    private var acPanel: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .center) {
                HStack(spacing: 6) {
                    Circle()
                        .fill(model.status?.airConditioner == true ? Pal.blue : Color.gray.opacity(0.5))
                        .frame(width: 8, height: 8)
                    Text(model.status?.airConditioner == true ? "空调已开启" : "空调已关闭")
                        .font(.system(size: 17, weight: .bold))
                }
                Spacer()
                if model.status?.airConditioner == true {
                    Button {
                        request(CarCommands.acStop())
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: "power").font(.caption)
                            Text("关闭空调").font(.footnote.weight(.semibold))
                        }
                        .foregroundStyle(Pal.blue)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 7)
                        .background(Pal.blue.opacity(0.10))
                        .clipShape(Capsule())
                    }
                    .buttonStyle(.plain)
                    .disabled(model.isSending)
                } else {
                    Button {
                        request(CarCommands.acStart(temp: model.acTemp, minutes: model.acMinutes))
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: "power").font(.caption)
                            Text("开启空调").font(.footnote.weight(.semibold))
                        }
                        .foregroundStyle(Pal.blue)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 7)
                        .background(Pal.blue.opacity(0.10))
                        .clipShape(Capsule())
                    }
                    .buttonStyle(.plain)
                    .disabled(model.isSending)
                }
            }
            HStack(alignment: .top, spacing: 14) {
                StepControl(
                    title: "温度",
                    valueText: "\(model.acTemp)",
                    unit: "℃",
                    canMinus: model.acTemp > 17,
                    canPlus: model.acTemp < 31,
                    onMinus: { model.setACTemp(model.acTemp - 1) },
                    onPlus: { model.setACTemp(model.acTemp + 1) }
                )
                StepControl(
                    title: "运行时长",
                    valueText: "\(model.acMinutes)",
                    unit: "分钟",
                    canMinus: model.acMinutes > 5,
                    canPlus: model.acMinutes < 30,
                    onMinus: { model.setACMinutes(model.acMinutes - 5) },
                    onPlus: { model.setACMinutes(model.acMinutes + 5) }
                )
            }
            Rectangle().fill(Pal.stroke).frame(height: 1)
            Text(acHint)
                .font(.caption2)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .card2()
    }

    private var acHint: String {
        var parts: [String] = ["燃油车会自动允许启动发动机进行预热 / 预冷。"]
        if let t = model.status?.cabinTemp {
            parts.append(String(format: "当前车厢温度 %.0f℃。", t))
        }
        parts.append("运行时长可选 5~30 分钟。")
        return parts.joined()
    }

    // MARK: 舒适 & 便捷

    private var comfortSection: some View {
        VStack(spacing: 10) {
            SectionHeader(title: "舒适 & 便捷", trailing: "轻触后二次确认")
            LazyVGrid(columns: four, spacing: 8) {
                ActionTile(
                    title: "空调",
                    subtitle: acTileSubtitle,
                    icon: "snowflake",
                    tint: Pal.blue,
                    highlighted: showAC && model.platform.usesBeanTech,
                    disabled: model.isSending
                ) {
                    tapAC()
                }
                ActionTile(
                    title: "关窗",
                    subtitle: anyWindowOpen ? "车窗未关" : "当前全关",
                    icon: "rectangle.grid.2x2.fill",
                    tint: Pal.mintDeep,
                    disabled: model.isSending
                ) {
                    request(CarCommands.windowClose())
                }
                ActionTile(
                    title: "天窗",
                    subtitle: model.status?.sunroof == true ? "天窗未关" : "当前已关",
                    icon: "square.dashed",
                    tint: Pal.mintDeep,
                    disabled: model.isSending
                ) {
                    request(CarCommands.sunroofClose())
                }
                ActionTile(
                    title: "寻车",
                    subtitle: "鸣笛闪灯",
                    icon: "scope",
                    tint: Pal.purple,
                    disabled: model.isSending
                ) {
                    request(CarCommands.whistleFlash())
                }
            }
        }
    }

    private var acTileSubtitle: String {
        if model.platform.usesBeanTech { return model.status?.airConditioner == true ? "已开启" : "已关闭" }
        if model.platform.mapsACToEngine { return "映射为远程启动" }
        return "通用指令"
    }

    private func tapAC() {
        if model.platform.usesBeanTech {
            withAnimation(.easeInOut(duration: 0.2)) {
                showAC.toggle()
            }
        } else if model.platform.mapsACToEngine {
            request(CarCommands.engineStart())
        } else {
            request(CarCommands.acStart(temp: model.acTemp, minutes: model.acMinutes))
        }
    }

    // MARK: 车辆 & 安全

    private var safetySection: some View {
        VStack(spacing: 10) {
            SectionHeader(title: "车辆 & 安全", trailing: "车辆周边请保持安全")
            LazyVGrid(columns: four, spacing: 8) {
                ActionTile(title: "启动", subtitle: "远程启动", icon: "power", tint: Pal.mintDeep, disabled: model.isSending) {
                    request(CarCommands.engineStart())
                }
                ActionTile(title: "熄火", subtitle: "远程熄火", icon: "power.circle", tint: Pal.red, disabled: model.isSending) {
                    request(CarCommands.engineStop())
                }
                ActionTile(title: "鸣笛", subtitle: "鸣笛", icon: "speaker.wave.2.fill", tint: Pal.orange, disabled: model.isSending) {
                    request(CarCommands.whistle())
                }
                ActionTile(title: "闪灯", subtitle: "闪灯", icon: "bolt.fill", tint: Pal.amber, disabled: model.isSending) {
                    request(CarCommands.flash())
                }
            }
        }
    }

    // MARK: 冬季 / 舒适包（仅 BeanTech）

    private var winterSection: some View {
        let st = model.status
        return VStack(spacing: 10) {
            SectionHeader(title: "冬季 / 舒适包", trailing: "点击切换 开 / 关")
            LazyVGrid(columns: four, spacing: 8) {
                ActionTile(title: "前除霜", subtitle: st?.frontDefroster == true ? "已开启" : "已关闭", icon: "snowflake", tint: Pal.blue, highlighted: st?.frontDefroster == true, disabled: model.isSending) {
                    let on = st?.frontDefroster ?? false
                    request(CarCommands.defrostFront(!on))
                }
                ActionTile(title: "后除霜", subtitle: st?.rearDefroster == true ? "已开启" : "已关闭", icon: "snowflake.circle", tint: Pal.blue, highlighted: st?.rearDefroster == true, disabled: model.isSending) {
                    let on = st?.rearDefroster ?? false
                    request(CarCommands.defrostBack(!on))
                }
                ActionTile(title: "方向盘加热", subtitle: st?.steerWheelHeat == true ? "已开启" : "已关闭", icon: "thermometer.sun.fill", tint: Pal.orange, highlighted: st?.steerWheelHeat == true, disabled: model.isSending) {
                    let on = st?.steerWheelHeat ?? false
                    request(CarCommands.steerWheelHeat(!on))
                }
                ActionTile(title: "主驾加热", subtitle: st?.seatHeatDriver == true ? "已开启" : "已关闭", icon: "flame.fill", tint: Pal.orange, highlighted: st?.seatHeatDriver == true, disabled: model.isSending) {
                    let on = st?.seatHeatDriver ?? false
                    request(CarCommands.seatHeat(front: true, on: !on))
                }
                ActionTile(title: "副驾加热", subtitle: st?.seatHeatPassenger == true ? "已开启" : "已关闭", icon: "flame.fill", tint: Pal.orange, highlighted: st?.seatHeatPassenger == true, disabled: model.isSending) {
                    let on = st?.seatHeatPassenger ?? false
                    request(CarCommands.seatHeat(front: false, on: !on))
                }
                ActionTile(title: "主驾通风", subtitle: st?.seatVentDriver == true ? "已开启" : "已关闭", icon: "wind", tint: Pal.mintDeep, highlighted: st?.seatVentDriver == true, disabled: model.isSending) {
                    let on = st?.seatVentDriver ?? false
                    request(CarCommands.seatVent(front: true, on: !on))
                }
                ActionTile(title: "副驾通风", subtitle: st?.seatVentPassenger == true ? "已开启" : "已关闭", icon: "wind", tint: Pal.mintDeep, highlighted: st?.seatVentPassenger == true, disabled: model.isSending) {
                    let on = st?.seatVentPassenger ?? false
                    request(CarCommands.seatVent(front: false, on: !on))
                }
            }
        }
    }

    // MARK: 底部

    private var noteCard: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: "checkmark.shield.fill")
                .foregroundStyle(Pal.mintDeep)
                .font(.subheadline)
                .padding(.top, 1)
            VStack(alignment: .leading, spacing: 3) {
                Text("指令会直接作用于车辆")
                    .font(.footnote.weight(.semibold))
                Text("每次下发前都会二次确认；锁车、关窗等状态以车辆回传结果为准，通常 5~15 秒生效。若车辆深度休眠会更久。")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .padding(14)
        .background(Pal.mintSoft)
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
    }

    private var footer: some View {
        Text("远程启动、空调等指令受车辆电量和环境限制，失败时会显示云端返回原因")
            .font(.caption2)
            .foregroundStyle(.secondary)
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity)
            .padding(.top, 2)
    }

    private func request(_ spec: CommandSpec) {
        if spec.confirmMessage != nil {
            pendingSpec = spec
        } else {
            Task { await model.send(spec) }
        }
    }
}
