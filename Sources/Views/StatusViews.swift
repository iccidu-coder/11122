import SwiftUI

struct StatusSection: View {
    @EnvironmentObject var model: AppModel

    private let twoColumns = [
        GridItem(.flexible(), spacing: 10),
        GridItem(.flexible(), spacing: 10),
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if let st = model.status {
                SectionHeader(title: "车况", systemImage: "gauge", trailing: acquisitionText(st))
                energyCard(st)
                statsCard(st)
                tireCard(st)
                doorWindowCard(st)
                deviceCard(st)
            } else {
                HStack(spacing: 8) {
                    ProgressView()
                    Text("正在读取车况…")
                        .foregroundStyle(.secondary)
                }
                .card()
            }
        }
    }

    private func acquisitionText(_ st: VehicleStatus) -> String {
        guard let ts = st.acquisitionTime else { return "" }
        return "采集于 \(formatAcquisition(ts))"
    }

    // MARK: - 油量 / 续航

    @ViewBuilder
    private func energyCard(_ st: VehicleStatus) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top, spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("剩余油量")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    HStack(alignment: .firstTextBaseline, spacing: 3) {
                        Text(st.fuelVolume.map { String(format: "%.0f", $0) } ?? "--")
                            .font(.system(size: 32, weight: .bold, design: .rounded))
                            .foregroundStyle(Theme.orange)
                            .monospacedDigit()
                        Text("L")
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(.secondary)
                    }
                }
                Spacer(minLength: 8)
                VStack(alignment: .trailing, spacing: 2) {
                    Text("综合续航")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    HStack(alignment: .firstTextBaseline, spacing: 3) {
                        Text(st.fuelRange.map { String(format: "%.0f", $0) } ?? "--")
                            .font(.system(size: 32, weight: .bold, design: .rounded))
                            .foregroundStyle(Theme.blue)
                            .monospacedDigit()
                        Text("km")
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(.secondary)
                    }
                }
            }
            if let gauge = st.fuelGauge {
                GaugeBar(value: gauge, total: 8, tint: Theme.orange)
                HStack {
                    Text("油表 \(Int(gauge)) / 8 格")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                    Spacer()
                    if let avg = st.avgFuelConsumption {
                        Text(String(format: "平均油耗 %.1f L/100km", avg))
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                }
            }
        }
        .card()
    }

    // MARK: - 其它数值

    @ViewBuilder
    private func statsCard(_ st: VehicleStatus) -> some View {
        LazyVGrid(columns: twoColumns, spacing: 10) {
            if let mileage = st.mileage {
                StatusTile(title: "行驶里程", value: fmtNum(mileage, unit: "km"), systemImage: "speedometer", tint: Theme.indigo)
            }
            if let temp = st.cabinTemp {
                StatusTile(title: "车厢温度", value: String(format: "%.0f ℃", temp), systemImage: "thermometer.medium", tint: Theme.red)
            }
            if let gear = st.gear, !gear.isEmpty {
                StatusTile(title: "档位", value: gear, systemImage: "gearshape.fill", tint: Theme.teal)
            }
            if let b = st.batteryPercent {
                StatusTile(title: st.evRange != nil ? "动力电池电量" : "蓄电池电量", value: String(format: "%.0f %%", b), systemImage: "bolt.fill", tint: Theme.green)
            }
            if let ev = st.evRange {
                StatusTile(title: "纯电续航", value: fmtNum(ev, unit: "km"), systemImage: "bolt.car.fill", tint: Theme.green)
            }
            if let avg = st.avgFuelConsumption, st.fuelGauge == nil {
                StatusTile(title: "平均油耗", value: String(format: "%.1f L/100km", avg), systemImage: "fuelpump.fill", tint: Theme.orange)
            }
            if let avgE = st.avgEnergyConsumption {
                StatusTile(title: "平均电耗", value: String(format: "%.1f kWh/100km", avgE), systemImage: "bolt.batteryblock.fill", tint: Theme.green)
            }
            if let volt = st.batteryVoltage {
                StatusTile(title: "电池电压", value: String(format: "%.1f V", volt), systemImage: "battery.75", tint: Theme.teal)
            }
            if let power = st.powerState, !power.isEmpty {
                StatusTile(title: "电源状态", value: power, systemImage: "power", tint: Theme.teal)
            }
        }
    }

    // MARK: - 胎压

    @ViewBuilder
    private func tireCard(_ st: VehicleStatus) -> some View {
        if st.tirePressureFL != nil || st.tirePressureFR != nil || st.tirePressureRL != nil || st.tirePressureRR != nil {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 8) {
                    IconBadge(systemImage: "circle.circle", tint: Theme.teal, size: 28)
                    Text("胎压 / 胎温")
                        .font(.headline)
                    Spacer(minLength: 0)
                    if st.anyTirePressureAlarm {
                        Pill(text: "异常", systemImage: "exclamationmark.triangle.fill", color: Theme.red)
                    }
                }
                LazyVGrid(columns: twoColumns, spacing: 10) {
                    tireTile("左前", st.tirePressureFL, st.tireTempFL, st.tirePressureAlarmFL)
                    tireTile("右前", st.tirePressureFR, st.tireTempFR, st.tirePressureAlarmFR)
                    tireTile("左后", st.tirePressureRL, st.tireTempRL, st.tirePressureAlarmRL)
                    tireTile("右后", st.tirePressureRR, st.tireTempRR, st.tirePressureAlarmRR)
                }
            }
            .card(padding: 14)
        }
    }

    private func tireTile(_ name: String, _ pressure: Double?, _ temp: Double?, _ alarm: Bool?) -> some View {
        let p = pressure.map { String(format: "%.0f kPa", $0) } ?? "--"
        let t = temp.map { String(format: "%.0f℃", $0) } ?? "--"
        return StatusTile(
            title: name,
            value: "\(p) · \(t)",
            systemImage: "circle.circle",
            tint: Theme.teal,
            alert: alarm == true
        )
    }

    // MARK: - 门窗

    @ViewBuilder
    private func doorWindowCard(_ st: VehicleStatus) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                IconBadge(systemImage: "car.fill", tint: Theme.blue, size: 28)
                Text("门窗")
                    .font(.headline)
                Spacer(minLength: 0)
            }
            Text("车门")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: 3), spacing: 6) {
                StateChip(title: "左前门", isOn: st.doorFrontLeft)
                StateChip(title: "右前门", isOn: st.doorFrontRight)
                StateChip(title: "左后门", isOn: st.doorRearLeft)
                StateChip(title: "右后门", isOn: st.doorRearRight)
                StateChip(title: "后备箱", isOn: st.doorTrunk)
                StateChip(title: "引擎盖", isOn: st.hood)
            }
            Text("车窗")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: 3), spacing: 6) {
                StateChip(title: "左前窗", isOn: st.windowFrontLeft)
                StateChip(title: "右前窗", isOn: st.windowFrontRight)
                StateChip(title: "左后窗", isOn: st.windowRearLeft)
                StateChip(title: "右后窗", isOn: st.windowRearRight)
                StateChip(title: "天窗", isOn: st.sunroof)
            }
            let hasAlarm = st.antitheft == true || st.oilAlarm == true || st.anyTirePressureAlarm
            if hasAlarm {
                HStack(spacing: 8) {
                    if st.antitheft == true {
                        Pill(text: "防盗激活", systemImage: "shield.fill", color: Theme.green)
                    }
                    if st.oilAlarm == true {
                        Pill(text: "油量低", systemImage: "exclamationmark.triangle.fill", color: Theme.red)
                    }
                    if st.anyTirePressureAlarm {
                        Pill(text: "胎压异常", systemImage: "exclamationmark.triangle.fill", color: Theme.red)
                    }
                }
            }
        }
        .card(padding: 14)
    }

    // MARK: - 设备状态

    @ViewBuilder
    private func deviceCard(_ st: VehicleStatus) -> some View {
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
        let known = items.filter { $0.1 != nil }
        if !known.isEmpty {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 8) {
                    IconBadge(systemImage: "slider.horizontal.3", tint: Theme.indigo, size: 28)
                    Text("设备状态")
                        .font(.headline)
                    Spacer(minLength: 0)
                }
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: 3), spacing: 6) {
                    ForEach(Array(known.enumerated()), id: \.offset) { _, item in
                        StateChip(title: item.0, isOn: item.1, onText: "开", offText: "关")
                    }
                }
            }
            .card(padding: 14)
        }
    }

    private func formatAcquisition(_ ms: Double) -> String {
        let date = Date(timeIntervalSince1970: ms / 1000)
        let f = DateFormatter()
        f.dateFormat = "MM-dd HH:mm:ss"
        return f.string(from: date)
    }
}
