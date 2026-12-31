import SwiftUI

struct StatusSection: View {
    @EnvironmentObject var model: AppModel

    private let twoColumns = [
        GridItem(.flexible(), spacing: 10),
        GridItem(.flexible(), spacing: 10),
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("车况")
                .font(.headline)
                .padding(.horizontal, 2)
            if let st = model.status {
                if let ts = st.acquisitionTime {
                    Text("数据采集时间：\(formatAcquisition(ts))")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .padding(.horizontal, 2)
                }
                mainGrid(st)
                tireCard(st)
                doorWindowCard(st)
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

    @ViewBuilder
    private func mainGrid(_ st: VehicleStatus) -> some View {
        LazyVGrid(columns: twoColumns, spacing: 10) {
            StatusTile(title: "剩余油量", value: fmtNum(st.fuelVolume, unit: "L"), systemImage: "fuelpump", tint: .orange)
            StatusTile(title: "综合续航", value: fmtNum(st.fuelRange, unit: "km"), systemImage: "gauge", tint: .blue)
            StatusTile(title: "行驶里程", value: fmtNum(st.mileage, unit: "km"), systemImage: "speedometer")
            if let gauge = st.fuelGauge {
                StatusTile(title: "油表格数", value: "\(Int(gauge)) / 8 格", systemImage: "fuelpump", tint: .orange)
            }
            if let temp = st.cabinTemp {
                StatusTile(title: "车厢温度", value: String(format: "%.0f ℃", temp), systemImage: "thermometer", tint: .red)
            }
            if let gear = st.gear, !gear.isEmpty {
                StatusTile(title: "档位", value: gear, systemImage: "gearshape")
            }
            if let b = st.batteryPercent {
                StatusTile(title: "动力电池电量", value: String(format: "%.0f %%", b), systemImage: "bolt.fill", tint: .green)
            }
            if let ev = st.evRange {
                StatusTile(title: "纯电续航", value: fmtNum(ev, unit: "km"), systemImage: "bolt.fill", tint: .green)
            }
            if let avg = st.avgFuelConsumption {
                StatusTile(title: "平均油耗", value: String(format: "%.1f L/100km", avg), systemImage: "fuelpump")
            }
            if let volt = st.batteryVoltage {
                StatusTile(title: "电池电压", value: String(format: "%.1f V", volt), systemImage: "bolt.fill")
            }
        }
    }

    @ViewBuilder
    private func tireCard(_ st: VehicleStatus) -> some View {
        if st.tirePressureFL != nil || st.tirePressureFR != nil || st.tirePressureRL != nil || st.tirePressureRR != nil {
            VStack(alignment: .leading, spacing: 10) {
                Label("胎压", systemImage: "gauge")
                    .font(.headline)
                LazyVGrid(columns: twoColumns, spacing: 10) {
                    tireTile("左前", st.tirePressureFL, st.tireTempFL, st.tirePressureAlarmFL)
                    tireTile("右前", st.tirePressureFR, st.tireTempFR, st.tirePressureAlarmFR)
                    tireTile("左后", st.tirePressureRL, st.tireTempRL, st.tirePressureAlarmRL)
                    tireTile("右后", st.tirePressureRR, st.tireTempRR, st.tirePressureAlarmRR)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(16)
            .background(Color(uiColor: .secondarySystemGroupedBackground))
            .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        }
    }

    private func tireTile(_ name: String, _ pressure: Double?, _ temp: Double?, _ alarm: Bool?) -> some View {
        let p = pressure.map { String(format: "%.0f kPa", $0) } ?? "--"
        let t = temp.map { String(format: "%.0f℃", $0) } ?? "--"
        return StatusTile(
            title: "\(name)轮胎",
            value: "\(p) · \(t)",
            systemImage: "circle.circle",
            tint: alarm == true ? .red : .primary,
            alert: alarm == true
        )
    }

    @ViewBuilder
    private func doorWindowCard(_ st: VehicleStatus) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Label("门窗与报警", systemImage: "car.fill")
                .font(.headline)
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: 4), spacing: 6) {
                StateChip(title: "左前门", isOn: st.doorFrontLeft)
                StateChip(title: "右前门", isOn: st.doorFrontRight)
                StateChip(title: "左后门", isOn: st.doorRearLeft)
                StateChip(title: "右后门", isOn: st.doorRearRight)
                StateChip(title: "后备箱", isOn: st.doorTrunk)
                StateChip(title: "引擎盖", isOn: st.hood)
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
                        Pill(text: "防盗激活", systemImage: "shield.fill", color: .green)
                    }
                    if st.oilAlarm == true {
                        Pill(text: "油量低", systemImage: "exclamationmark.triangle.fill", color: .red)
                    }
                    if st.anyTirePressureAlarm {
                        Pill(text: "胎压异常", systemImage: "exclamationmark.triangle.fill", color: .red)
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .background(Color(uiColor: .secondarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
    }

    private func formatAcquisition(_ ms: Double) -> String {
        let date = Date(timeIntervalSince1970: ms / 1000)
        let f = DateFormatter()
        f.dateFormat = "MM-dd HH:mm:ss"
        return f.string(from: date)
    }
}
