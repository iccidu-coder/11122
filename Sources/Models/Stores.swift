import Foundation
import SwiftUI
import Combine

// MARK: - 行程 / 里程记录（本机按天记录，用于「行程」页估算）

struct TripPoint: Codable, Identifiable {
    var id: UUID = UUID()
    let date: Date
    let mileage: Double
}

final class TripStore: ObservableObject {
    static let shared = TripStore()
    private let key = "gwm.tripPoints"
    private let maxPoints = 730
    @Published private(set) var points: [TripPoint] = []

    init() {
        load()
    }

    private func load() {
        guard let data = UserDefaults.standard.data(forKey: key),
              let list = try? JSONDecoder().decode([TripPoint].self, from: data) else {
            points = []
            return
        }
        points = list.sorted { $0.date < $1.date }
    }

    private func save() {
        if let data = try? JSONEncoder().encode(points) {
            UserDefaults.standard.set(data, forKey: key)
        }
    }

    /// 每次刷新车况成功后调用：同一天只保留最后一次读数；里程回退（异常数据）忽略。
    func record(mileage: Double) {
        guard mileage >= 0 else { return }
        let now = Date()
        if let last = points.last, Calendar.current.isDate(last.date, inSameDayAs: now) {
            if abs(last.mileage - mileage) < 0.01 { return }
            if mileage < last.mileage { return }
            let updated = TripPoint(id: last.id, date: now, mileage: mileage)
            points[points.count - 1] = updated
        } else {
            if let last = points.last, mileage < last.mileage { return }
            points.append(TripPoint(date: now, mileage: mileage))
            if points.count > maxPoints {
                points = Array(points.suffix(maxPoints))
            }
        }
        save()
    }

    var latestMileage: Double? { points.last?.mileage }

    /// 从 daysAgo 天前（含）到今天的里程增量；没有更早读数时退回“有记录以来”。
    func mileage(daysBack: Int) -> Double? {
        guard let last = points.last else { return nil }
        let cal = Calendar.current
        guard let startDay = cal.date(byAdding: .day, value: -daysBack, to: cal.startOfDay(for: Date())) else { return nil }
        if let base = points.last(where: { $0.date <= startDay }) {
            return max(0, last.mileage - base.mileage)
        }
        if let firstInRange = points.first(where: { $0.date >= startDay }) {
            return max(0, last.mileage - firstInRange.mileage)
        }
        return nil
    }

    /// 最近 7 天的每日里程增量（按周一~周日排列的最近 7 天）。
    func last7Days() -> [(label: String, value: Double, isToday: Bool)] {
        let cal = Calendar.current
        let today = cal.startOfDay(for: Date())
        let weekLabels = ["一", "二", "三", "四", "五", "六", "日"]
        var result: [(label: String, value: Double, isToday: Bool)] = []
        for offset in stride(from: 6, through: 0, by: -1) {
            guard let day = cal.date(byAdding: .day, value: -offset, to: today) else { continue }
            let weekday = cal.component(.weekday, from: day) // 1=Sun
            let idx = (weekday + 5) % 7
            let value = dayDelta(for: day)
            result.append((label: weekLabels[idx], value: value, isToday: offset == 0))
        }
        return result
    }

    /// 某一天的里程增量（当天最后读数 - 前一天最后读数；没有前一天则以当天第一次读数起算）。
    private func dayDelta(for day: Date) -> Double {
        let cal = Calendar.current
        let dayPoints = points.filter { cal.isDate($0.date, inSameDayAs: day) }
        guard let lastToday = dayPoints.last else { return 0 }
        let prevDays = points.filter { $0.date < cal.startOfDay(for: day) }
        guard let prev = prevDays.last else { return 0 }
        return max(0, lastToday.mileage - prev.mileage)
    }

    /// 最近 N 条按天汇总的里程记录（最新在前）。
    func recentDays(limit: Int = 8) -> [(date: Date, mileage: Double, delta: Double)] {
        let cal = Calendar.current
        var byDay: [(Date, Double)] = []
        for p in points {
            let d = cal.startOfDay(for: p.date)
            if let i = byDay.firstIndex(where: { $0.0 == d }) {
                byDay[i].1 = max(byDay[i].1, p.mileage)
            } else {
                byDay.append((d, p.mileage))
            }
        }
        var out: [(date: Date, mileage: Double, delta: Double)] = []
        for (i, item) in byDay.enumerated() {
            let delta = i > 0 ? max(0, item.1 - byDay[i - 1].1) : 0
            out.append((date: item.0, mileage: item.1, delta: delta))
        }
        return Array(out.suffix(limit).reversed())
    }
}

// MARK: - 加油记账（本机存储，用于「油耗」页）

struct FuelEntry: Codable, Identifiable, Equatable {
    var id: UUID = UUID()
    let date: Date
    let mileage: Double
    let liters: Double
    let price: Double
    let station: String

    var total: Double { liters * price }
}

final class FuelStore: ObservableObject {
    static let shared = FuelStore()
    private let key = "gwm.fuelEntries"
    @Published var entries: [FuelEntry] = []

    init() {
        load()
    }

    private func load() {
        guard let data = UserDefaults.standard.data(forKey: key),
              let list = try? JSONDecoder().decode([FuelEntry].self, from: data) else {
            entries = []
            return
        }
        entries = list.sorted { $0.mileage < $1.mileage }
    }

    private func save() {
        if let data = try? JSONEncoder().encode(entries) {
            UserDefaults.standard.set(data, forKey: key)
        }
    }

    func add(_ entry: FuelEntry) {
        entries.append(entry)
        entries.sort { $0.mileage < $1.mileage }
        save()
    }

    func remove(_ entry: FuelEntry) {
        entries.removeAll { $0.id == entry.id }
        save()
    }

    func clearAll() {
        entries = []
        save()
    }

    // MARK: 统计（按里程升序的 entries 计算）

    /// 每笔记录对应的百公里油耗（需要与上一笔的里程差 > 0）。
    var consumptions: [(entry: FuelEntry, value: Double)] {
        guard entries.count >= 2 else { return [] }
        var out: [(entry: FuelEntry, value: Double)] = []
        for i in 1..<entries.count {
            let dist = entries[i].mileage - entries[i - 1].mileage
            if dist > 0 {
                out.append((entry: entries[i], value: entries[i].liters / dist * 100))
            }
        }
        return out
    }

    /// 加权平均油耗 = 累计加油量（除去首笔） / 统计里程 × 100。
    var avgConsumption: Double? {
        guard let first = entries.first, let last = entries.last, entries.count >= 3 else { return nil }
        let dist = last.mileage - first.mileage
        guard dist > 0 else { return nil }
        let liters = entries.dropFirst().reduce(0) { $0 + $1.liters }
        return liters / dist * 100
    }

    var lastConsumption: Double? { consumptions.last?.value }

    var totalCost: Double { entries.reduce(0) { $0 + $1.total } }
    var totalLiters: Double { entries.reduce(0) { $0 + $1.liters } }

    var spanKm: Double {
        guard let first = entries.first, let last = entries.last else { return 0 }
        return max(0, last.mileage - first.mileage)
    }

    var costPerKm: Double? {
        guard entries.count >= 2, spanKm > 0 else { return nil }
        let cost = entries.dropFirst().reduce(0) { $0 + $1.total }
        return cost / spanKm
    }

    /// 近 n 个月的加油花费（用于柱状图）。
    func monthlyCost(months: Int = 6) -> [(label: String, value: Double)] {
        let cal = Calendar.current
        let now = Date()
        var out: [(label: String, value: Double)] = []
        for offset in stride(from: months - 1, through: 0, by: -1) {
            guard let monthDate = cal.date(byAdding: .month, value: -offset, to: now) else { continue }
            let y = cal.component(.year, from: monthDate)
            let m = cal.component(.month, from: monthDate)
            let sum = entries.filter {
                cal.component(.year, from: $0.date) == y && cal.component(.month, from: $0.date) == m
            }.reduce(0) { $0 + $1.total }
            out.append((label: "\(m)月", value: sum))
        }
        return out
    }
}
