import SwiftUI

/// 相对时间描述
func agoText(_ date: Date?) -> String {
    guard let d = date else { return "尚未更新" }
    let s = Int(Date().timeIntervalSince(d))
    if s < 60 { return "刚刚" }
    if s < 3600 { return "\(s / 60) 分钟前" }
    if s < 86400 { return "\(s / 3600) 小时前" }
    let f = DateFormatter()
    f.dateFormat = "MM-dd HH:mm"
    return f.string(from: d)
}

// MARK: - 车况页

enum DashboardSheet: String, Identifiable {
    case settings
    case look

    var id: String { rawValue }
}

struct DashboardView: View {
    @EnvironmentObject var model: AppModel
    @State private var activeSheet: DashboardSheet?
    @State private var pendingSpec: CommandSpec?
    var goRemote: () -> Void

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                topBar
                if let err = model.statusError, !err.isEmpty {
                    Banner(text: err)
                }
                if let st = model.status, !st.warnings.isEmpty {
                    Banner(text: st.warnings.joined(separator: " · "), tint: Pal.red)
                }
                heroCard
                if let st = model.status {
                    quickActions(st)
                    currentStateCard(st)
                    energyCard(st)
                    healthCard(st)
                    deviceCard(st)
                } else {
                    loadingCard
                }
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
        .sheet(item: $activeSheet) { sheet in
            switch sheet {
            case .settings:
                SettingsView()
            case .look:
                VehicleLookSheet()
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

    // MARK: 顶部栏

    private var seriesLine: String {
        guard let v = model.selectedVehicle else { return "GWM 钥匙" }
        let parts = [v.brandName, v.seriesName].compactMap { $0 }.filter { !$0.isEmpty }
        return parts.isEmpty ? "GWM 钥匙" : parts.joined(separator: " · ").uppercased()
    }

    private var topBar: some View {
        HStack(alignment: .center, spacing: 8) {
            VStack(alignment: .leading, spacing: 3) {
                Text(seriesLine)
                    .font(.system(size: 10, weight: .semibold))
                    .tracking(1.2)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                Text(model.selectedVehicle?.displayName ?? "我的座驾")
                    .font(.system(size: 25, weight: .heavy))
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                HStack(spacing: 5) {
                    Circle()
                        .fill(model.status != nil ? Pal.mint : Color.gray.opacity(0.5))
                        .frame(width: 6, height: 6)
                    Text(model.status != nil ? "云端已同步 · \(agoText(model.lastUpdated))" : "正在同步车况…")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }
            Spacer(minLength: 6)
            if model.vehicles.count > 1 {
                switchMenu
            }
            circleButton(icon: "arrow.clockwise", spinning: model.isLoading) {
                Task { await model.refreshStatus() }
            }
            circleButton(icon: "gearshape.fill", spinning: false) {
                activeSheet = .settings
            }
        }
    }

    private var switchMenu: some View {
        Menu {
            ForEach(model.vehicles) { v in
                Button {
                    model.selectVehicle(v)
                    Task { await model.refreshStatus() }
                } label: {
                    Text(v.displayName)
                }
            }
        } label: {
            ZStack {
                Circle().fill(Pal.card).frame(width: 38, height: 38)
                Circle().stroke(Pal.stroke, lineWidth: 1).frame(width: 38, height: 38)
                Image(systemName: "car.2.fill")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Color.primary)
            }
        }
    }

    private func circleButton(icon: String, spinning: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            ZStack {
                Circle().fill(Pal.card).frame(width: 38, height: 38)
                Circle().stroke(Pal.stroke, lineWidth: 1).frame(width: 38, height: 38)
                if spinning {
                    ProgressView().scaleEffect(0.7)
                } else {
                    Image(systemName: icon)
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(Color.primary)
                }
            }
        }
        .buttonStyle(.plain)
        .disabled(spinning)
    }

    // MARK: 主卡片

    private var heroTitle: String {
        guard let st = model.status else { return "读取中" }
        if let locked = st.doorsLocked { return locked ? "已闭锁" : "未锁车" }
        return "状态未知"
    }

    private var heroColor: Color {
        guard let st = model.status else { return Color.secondary }
        if let locked = st.doorsLocked { return locked ? Pal.mintDeep : Pal.amber }
        return Color.secondary
    }

    private var heroSubtitle: String {
        guard let st = model.status else { return "正在获取车辆状态…" }
        if !st.warnings.isEmpty { return st.warnings.joined(separator: " · ") }
        if st.doorsLocked == true { return "门窗已关 · 安全停放" }
        return "车辆处于解锁状态"
    }

    private var heroCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .top, spacing: 8) {
                VStack(alignment: .leading, spacing: 5) {
                    Text(model.status?.doorsLocked == true ? "LOCKED · SECURE" : "VEHICLE · STATUS")
                        .font(.system(size: 10, weight: .semibold))
                        .tracking(1.4)
                        .foregroundStyle(.secondary)
                    HStack(spacing: 7) {
                        Circle().fill(heroColor).frame(width: 9, height: 9)
                        Text(heroTitle)
                            .font(.system(size: 26, weight: .heavy))
                    }
                    Text(heroSubtitle)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                }
                Spacer(minLength: 6)
                Pill(text: "云端在线", systemImage: "cloud.fill", color: Pal.mintDeep)
            }

            ZStack {
                Ellipse()
                    .fill(Pal.mint.opacity(0.10))
                    .frame(width: 250, height: 92)
                    .blur(radius: 12)
                CarArtView(paint: model.paint)
                    .frame(height: 128)
                    .padding(.horizontal, 2)
            }
            .frame(maxWidth: .infinity)
            .frame(height: 136)
            .contentShape(Rectangle())
            .onTapGesture { activeSheet = .look }

            Text("轻点车辆可设置颜色 / 车牌")
                .font(.system(size: 10))
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity)
                .padding(.bottom, 2)

            HStack(alignment: .bottom) {
                VStack(alignment: .leading, spacing: 3) {
                    if !model.plate.isEmpty {
                        PlateBadge(text: model.plate)
                    }
                    Text(maskedVin(model.selectedVehicle?.vin ?? ""))
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                    Text("里程 \(fmtNum(model.status?.mileage, unit: "km"))")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Text("更新 \(agoText(model.lastUpdated))")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
        }
        .card2(padding: 18)
    }

    // MARK: 快捷操作

    private func quickActions(_ st: VehicleStatus) -> some View {
        HStack(spacing: 8) {
            ActionTile(
                title: "解锁",
                subtitle: st.doorsLocked == true ? "一键解锁车门" : "当前未锁",
                icon: "lock.open.fill",
                tint: Pal.amber,
                highlighted: st.doorsLocked == true,
                disabled: model.isSending
            ) {
                request(CarCommands.unlock())
            }
            ActionTile(
                title: "空调",
                subtitle: "开启空调",
                icon: "snowflake",
                tint: Pal.blue,
                disabled: model.isSending
            ) {
                goRemote()
            }
            ActionTile(
                title: "关窗",
                subtitle: anyWindowOpen(st) ? "车窗未关" : "当前全关",
                icon: "rectangle.grid.2x2.fill",
                tint: Pal.mintDeep,
                disabled: model.isSending
            ) {
                request(CarCommands.windowClose())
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

    private func anyWindowOpen(_ st: VehicleStatus) -> Bool {
        st.windowFrontLeft == true || st.windowFrontRight == true || st.windowRearLeft == true || st.windowRearRight == true
    }

    // MARK: 车辆当前状态

    private func currentStateCard(_ st: VehicleStatus) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline) {
                Text("车辆当前状态")
                    .font(.headline)
                Spacer()
                if let tbox = st.tboxStatus, !tbox.isEmpty, tbox != "0" {
                    Pill(text: "T-Box \(tbox)", systemImage: "antenna.radiowaves.left.and.right", color: Pal.mintDeep)
                }
            }
            HStack(spacing: 0) {
                StatCell(title: "档位", value: gearText(st), tint: Pal.mintDeep)
                Rectangle().fill(Pal.stroke).frame(width: 1, height: 28)
                StatCell(title: "引擎", value: st.engineText, tint: st.engineState == "2" ? Pal.mintDeep : Color.primary)
                    .padding(.leading, 10)
                Rectangle().fill(Pal.stroke).frame(width: 1, height: 28)
                StatCell(title: "空调", value: st.acText, tint: st.airConditioner == true ? Pal.blue : Color.primary)
                    .padding(.leading, 10)
            }
            .padding(12)
            .background(Pal.inset)
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))

            HStack(spacing: 6) {
                if let t = st.cabinTemp {
                    Label(String(format: "车厢温度 %.0f℃", t), systemImage: "thermometer.medium")
                }
                Spacer(minLength: 4)
                if let p = st.powerState, !p.isEmpty, p != "0" {
                    Label("电源 \(p)", systemImage: "power")
                }
            }
            .font(.caption2)
            .foregroundStyle(.secondary)
        }
        .card2()
    }

    private func gearText(_ st: VehicleStatus) -> String {
        if let g = st.gear, !g.isEmpty { return g }
        return "--"
    }

    // MARK: 能源 & 续航

    private func fuelRatio(_ st: VehicleStatus) -> Double {
        if let g = st.fuelGauge, g > 0 { return min(1, g / 8) }
        if let v = st.fuelVolume, v > 0 { return min(1, v / 55) }
        return 0
    }

    private func fuelPercentText(_ st: VehicleStatus) -> String {
        if let g = st.fuelGauge, g > 0 { return "\(Int((min(1, g / 8) * 100).rounded()))%" }
        if let v = st.fuelVolume, v > 0 { return "\(Int((min(1, v / 55) * 100).rounded()))%" }
        return "--"
    }

    private func energyCard(_ st: VehicleStatus) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .center, spacing: 10) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("能源 & 续航")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    HStack(alignment: .firstTextBaseline, spacing: 4) {
                        Text(st.fuelRange.map { String(format: "%.0f", $0) } ?? "--")
                            .font(.system(size: 34, weight: .heavy, design: .rounded))
                            .monospacedDigit()
                        Text("km")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.secondary)
                    }
                    Text(energySubline(st))
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
                Spacer(minLength: 6)
                RingGauge(ratio: fuelRatio(st), tint: Pal.orange, title: fuelPercentText(st), subtitle: "油量")
            }
            Rectangle().fill(Pal.stroke).frame(height: 1)
            HStack(spacing: 0) {
                StatCell(title: "剩余油量", value: st.fuelVolume.map { String(format: "%.0f", $0) } ?? "--", unit: "L", tint: Pal.orange)
                StatCell(title: "平均油耗", value: st.avgFuelConsumption.map { String(format: "%.1f", $0) } ?? "--", unit: "L/100km")
                StatCell(title: "车厢温度", value: st.cabinTemp.map { String(format: "%.0f", $0) } ?? "--", unit: "℃", tint: Pal.red)
            }
        }
        .card2()
    }

    private func energySubline(_ st: VehicleStatus) -> String {
        var parts: [String] = []
        if let g = st.fuelGauge, g > 0 { parts.append("油表 \(Int(g)) / 8 格") }
        if let v = st.fuelVolume { parts.append("剩余 \(String(format: "%.0f", v)) L") }
        if let ev = st.evRange { parts.append("纯电 \(String(format: "%.0f", ev)) km") }
        return parts.isEmpty ? "暂无油量数据" : parts.joined(separator: " · ")
    }

    // MARK: 轮胎 & 车身

    private func healthCard(_ st: VehicleStatus) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline) {
                Text("轮胎 & 车身")
                    .font(.headline)
                Spacer()
                Pill(
                    text: st.warnings.isEmpty ? "状态正常" : "\(st.warnings.count) 项提醒",
                    systemImage: st.warnings.isEmpty ? "checkmark.shield.fill" : "exclamationmark.triangle.fill",
                    color: st.warnings.isEmpty ? Pal.mintDeep : Pal.amber
                )
            }
            HStack(alignment: .center, spacing: 4) {
                VStack(alignment: .leading, spacing: 16) {
                    tireBlock("左前", st.tirePressureFL, st.tireTempFL, st.tirePressureAlarmFL)
                    tireBlock("左后", st.tirePressureRL, st.tireTempRL, st.tirePressureAlarmRL)
                }
                Spacer(minLength: 4)
                Image(systemName: "car.fill")
                    .font(.system(size: 54))
                    .foregroundStyle(Pal.mint.opacity(0.32))
                Spacer(minLength: 4)
                VStack(alignment: .trailing, spacing: 16) {
                    tireBlock("右前", st.tirePressureFR, st.tireTempFR, st.tirePressureAlarmFR)
                    tireBlock("右后", st.tirePressureRR, st.tireTempRR, st.tirePressureAlarmRR)
                }
            }
            .padding(.vertical, 4)

            Rectangle().fill(Pal.stroke).frame(height: 1)

            HStack(spacing: 0) {
                miniStatus(
                    icon: st.doorsLocked == true ? "lock.fill" : "lock.open.fill",
                    title: "门锁",
                    value: st.doorsLocked == true ? "已闭锁" : (st.doorsLocked == false ? "未锁" : "未知"),
                    alert: st.doorsLocked == false
                )
                miniStatus(
                    icon: "rectangle.grid.2x2.fill",
                    title: "车窗",
                    value: anyWindowOpen(st) ? "未关" : (st.windowFrontLeft == nil ? "未知" : "全关"),
                    alert: anyWindowOpen(st)
                )
                miniStatus(
                    icon: "square.dashed",
                    title: "天窗",
                    value: st.sunroof == true ? "未关" : (st.sunroof == false ? "已关" : "未知"),
                    alert: st.sunroof == true
                )
                miniStatus(
                    icon: "car.rear",
                    title: "尾门",
                    value: st.doorTrunk == true ? "未关" : (st.doorTrunk == false ? "已关" : "未知"),
                    alert: st.doorTrunk == true
                )
            }
        }
        .card2()
    }

    private func tireBlock(_ name: String, _ pressure: Double?, _ temp: Double?, _ alarm: Bool?) -> some View {
        VStack(alignment: name.hasPrefix("左") ? .leading : .trailing, spacing: 2) {
            Text(name)
                .font(.system(size: 10))
                .foregroundStyle(.secondary)
            HStack(alignment: .firstTextBaseline, spacing: 2) {
                Text(pressure.map { String(format: "%.2f", $0 / 100) } ?? "--")
                    .font(.system(size: 18, weight: .bold, design: .rounded))
                    .foregroundStyle(alarm == true ? Pal.red : Color.primary)
                    .monospacedDigit()
                Text("bar")
                    .font(.system(size: 9))
                    .foregroundStyle(.secondary)
            }
            Text(temp.map { String(format: "%.0f℃", $0) } ?? "--")
                .font(.system(size: 10))
                .foregroundStyle(.secondary)
        }
    }

    private func miniStatus(icon: String, title: String, value: String, alert: Bool) -> some View {
        VStack(spacing: 4) {
            IconBadge(systemImage: icon, tint: alert ? Pal.amber : Pal.mintDeep, size: 30)
            Text(title)
                .font(.system(size: 10))
                .foregroundStyle(.secondary)
            Text(value)
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(alert ? Pal.amber : Color.primary)
        }
        .frame(maxWidth: .infinity)
    }

    // MARK: 设备状态

    private func deviceItems(_ st: VehicleStatus) -> [(String, Bool?)] {
        let items: [(String, Bool?)] = [
            ("空调", st.airConditioner),
            ("自动模式", st.acAutoMode),
            ("前除霜", st.frontDefroster),
            ("后除霜", st.rearDefroster),
            ("方向盘加热", st.steerWheelHeat),
            ("座舱清洁", st.cabinClean),
            ("风挡加热", st.windshieldHeat),
            ("近光灯", st.lowBeam),
            ("远光灯", st.highBeam),
            ("防盗", st.antitheft),
        ]
        return items.filter { $0.1 != nil }
    }

    @ViewBuilder
    private func deviceCard(_ st: VehicleStatus) -> some View {
        let known = deviceItems(st)
        if !known.isEmpty {
            VStack(alignment: .leading, spacing: 10) {
                Text("设备状态")
                    .font(.headline)
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: 3), spacing: 6) {
                    ForEach(Array(known.enumerated()), id: \.offset) { _, item in
                        StateChip(title: item.0, isOn: item.1, onText: "开", offText: "关")
                    }
                }
            }
            .card2()
        }
    }

    // MARK: 其它

    private var loadingCard: some View {
        HStack(spacing: 8) {
            ProgressView()
            Text("正在读取车况…")
                .foregroundStyle(.secondary)
        }
        .card2()
    }

    private var footer: some View {
        Text("下拉可刷新车况 · 数据来自长城汽车云\n驾驶时请勿操作手机，安全第一")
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
