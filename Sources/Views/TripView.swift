import SwiftUI

/// 行程页（基于本机按天记录的里程变化估算）
struct TripView: View {
    @EnvironmentObject var model: AppModel
    @ObservedObject private var trip = TripStore.shared
    @State private var range: Int = 0 // 0 周 / 1 月 / 2 年

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                header
                rangePicker
                summaryCard
                distributionCard
                analysisCard
                recentCard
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
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text("JOURNEY · 03")
                .font(.system(size: 10, weight: .semibold))
                .tracking(1.2)
                .foregroundStyle(.secondary)
            Text("行程")
                .font(.system(size: 26, weight: .heavy))
            HStack(spacing: 5) {
                Circle().fill(Pal.mint).frame(width: 6, height: 6)
                Text("每次刷新车况时在本机记录里程 · 不依赖私有云")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var rangePicker: some View {
        HStack(spacing: 6) {
            rangeButton(0, "周")
            rangeButton(1, "月")
            rangeButton(2, "年")
        }
        .padding(4)
        .background(Pal.inset)
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    private func rangeButton(_ idx: Int, _ title: String) -> some View {
        Button {
            withAnimation(.easeInOut(duration: 0.15)) { range = idx }
        } label: {
            Text(title)
                .font(.footnote.weight(.semibold))
                .foregroundStyle(range == idx ? Color.white : Color.secondary)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 9)
                .background(range == idx ? Pal.mintDeep : Color.clear)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
        .buttonStyle(.plain)
    }

    private var days: Int {
        if range == 0 { return 6 }
        if range == 1 { return 29 }
        return 364
    }

    private var periodTitle: String {
        if range == 0 { return "本周里程" }
        if range == 1 { return "近 30 天里程" }
        return "近 365 天里程"
    }

    private var periodValue: Double {
        trip.mileage(daysBack: days) ?? 0
    }

    private var summaryCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("里程统计")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Spacer()
                Pill(text: "今日 \(fmtDelta(trip.mileage(daysBack: 0)))", systemImage: "calendar", color: Pal.mintDeep)
            }
            Text(periodTitle)
                .font(.caption)
                .foregroundStyle(.secondary)
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text(String(format: "%.1f", periodValue))
                    .font(.system(size: 38, weight: .heavy, design: .rounded))
                    .monospacedDigit()
                Text("km")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.secondary)
            }
            HStack(spacing: 6) {
                Pill(text: "\(trip.points.count) 个记录日", systemImage: "list.bullet", color: Pal.blue)
                Pill(text: "总里程 \(fmtNum(trip.latestMileage, unit: "km"))", systemImage: "speedometer", color: Pal.indigo)
            }
        }
        .card2()
    }

    private func fmtDelta(_ v: Double?) -> String {
        guard let v = v else { return "--" }
        return String(format: "%.1f km", v)
    }

    private var distributionCard: some View {
        let raw = trip.last7Days()
        let items: [(label: String, value: Double)] = raw.map { (label: $0.label, value: $0.value) }
        let hasData = items.contains { $0.value > 0 }
        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("最近 7 天里程分布")
                    .font(.headline)
                Spacer()
                Pill(text: String(format: "%.1f km", items.reduce(0) { $0 + $1.value }), systemImage: "chart.bar.fill", color: Pal.mintDeep)
            }
            if hasData {
                MiniBars(items: items, tint: Pal.mint, height: 96)
            } else {
                Text("记录还不够：保持 App 每天至少打开刷新一次车况，这里就会逐日累积里程。")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.vertical, 14)
            }
        }
        .card2()
    }

    private var analysisCard: some View {
        HStack(alignment: .top, spacing: 10) {
            IconBadge(systemImage: "chart.xyaxis.line", tint: Pal.indigo, size: 34)
            VStack(alignment: .leading, spacing: 3) {
                Text("驾驶分析")
                    .font(.headline)
                Text("加速、急刹、急转与驾驶评分需要连续 GPS 轨迹，当前云端车况接口只返回最新一条数据，暂无法计算。")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .card2()
    }

    @ViewBuilder
    private var recentCard: some View {
        let rows = trip.recentDays(limit: 8)
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("最近里程记录")
                    .font(.headline)
                Spacer()
                Text("按天汇总")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
            if rows.isEmpty {
                Text("暂无记录")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            } else {
                ForEach(Array(rows.enumerated()), id: \.offset) { _, row in
                    HStack(spacing: 10) {
                        IconBadge(systemImage: "road.lanes", tint: Pal.mintDeep, size: 32)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(dayTitle(row.date))
                                .font(.footnote.weight(.semibold))
                            Text("总里程 \(fmtNum(row.mileage, unit: "km"))")
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        }
                        Spacer(minLength: 4)
                        Text(row.delta > 0 ? String(format: "+%.1f km", row.delta) : "--")
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(row.delta > 0 ? Pal.mintDeep : Color.secondary)
                            .monospacedDigit()
                    }
                }
            }
        }
        .card2()
    }

    private func dayTitle(_ date: Date) -> String {
        let f = DateFormatter()
        f.dateFormat = "MM 月 dd 日"
        return f.string(from: date)
    }

    private var footer: some View {
        Text("行程数据只保存在本机，卸载或清除数据后不可恢复")
            .font(.caption2)
            .foregroundStyle(.secondary)
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity)
            .padding(.top, 2)
    }
}
