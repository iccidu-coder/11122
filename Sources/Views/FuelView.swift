import SwiftUI

/// 油耗（本机加油记账）
struct FuelView: View {
    @ObservedObject private var store = FuelStore.shared
    @State private var showAdd = false
    @State private var pendingDelete: FuelEntry?

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                header
                if store.entries.isEmpty {
                    emptyCard
                } else {
                    summaryCard
                    statsGrid
                    trendCard
                    monthlyCard
                    listCard
                }
                footer
            }
            .padding(.horizontal, 16)
            .padding(.top, 6)
            .padding(.bottom, 120)
        }
        .background(Pal.bg.ignoresSafeArea())
        .sheet(isPresented: $showAdd) {
            AddFuelSheet(latestMileage: store.entries.last?.mileage ?? TripStore.shared.latestMileage)
        }
        .confirmationDialog(
            "删除这条加油记录？",
            isPresented: Binding(
                get: { pendingDelete != nil },
                set: { if !$0 { pendingDelete = nil } }
            ),
            titleVisibility: .visible
        ) {
            if let entry = pendingDelete {
                Button("删除", role: .destructive) {
                    store.remove(entry)
                    pendingDelete = nil
                }
            }
            Button("取消", role: .cancel) {
                pendingDelete = nil
            }
        }
    }

    // MARK: 顶部

    private var header: some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 3) {
                Text("FUEL · 04")
                    .font(.system(size: 10, weight: .semibold))
                    .tracking(1.2)
                    .foregroundStyle(.secondary)
                Text("油耗")
                    .font(.system(size: 26, weight: .heavy))
                HStack(spacing: 5) {
                    Circle().fill(Pal.mint).frame(width: 6, height: 6)
                    Text("每一滴油，都算得清楚")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }
            Spacer(minLength: 6)
            Button {
                showAdd = true
            } label: {
                HStack(spacing: 4) {
                    Image(systemName: "plus").font(.caption.weight(.bold))
                    Text("记一笔").font(.footnote.weight(.semibold))
                }
                .foregroundStyle(Color.white)
                .padding(.horizontal, 14)
                .padding(.vertical, 9)
                .background(Pal.mintDeep)
                .clipShape(Capsule())
            }
            .buttonStyle(.plain)
            .padding(.top, 6)
        }
    }

    private var emptyCard: some View {
        VStack(spacing: 10) {
            IconBadge(systemImage: "fuelpump.fill", tint: Pal.mintDeep, size: 54)
            Text("还没有加油记录")
                .font(.headline)
            Text("每次加油时点右上角「记一笔」，填上里程表读数、加油量和单价，App 会在本机帮你算平均油耗、单次油耗和花费趋势。")
                .font(.caption)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            Button {
                showAdd = true
            } label: {
                Text("+ 记第一笔")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(Color.white)
                    .padding(.horizontal, 18)
                    .padding(.vertical, 10)
                    .background(Pal.mintDeep)
                    .clipShape(Capsule())
            }
            .buttonStyle(.plain)
            .padding(.top, 4)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 22)
        .padding(.horizontal, 12)
        .background(Pal.card)
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).stroke(Pal.stroke, lineWidth: 1))
    }

    // MARK: 汇总

    private var avgText: String {
        guard let avg = store.avgConsumption else { return "--" }
        return String(format: "%.2f", avg)
    }

    private var lastText: String {
        guard let last = store.lastConsumption else { return "--" }
        return String(format: "%.2f", last)
    }

    private var markerRatio: Double {
        guard let avg = store.avgConsumption else { return 0 }
        return max(0, min(1, avg / 14))
    }

    private var summaryCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top, spacing: 8) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("平均油耗 · 加权")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    HStack(alignment: .firstTextBaseline, spacing: 4) {
                        Text(avgText)
                            .font(.system(size: 36, weight: .heavy, design: .rounded))
                            .monospacedDigit()
                        Text("L/100km")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.secondary)
                    }
                }
                Spacer(minLength: 4)
                VStack(alignment: .trailing, spacing: 2) {
                    Text("最近单次")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Text(lastText)
                        .font(.system(size: 20, weight: .bold, design: .rounded))
                        .foregroundStyle(Pal.mintDeep)
                        .monospacedDigit()
                    Text("共 \(store.entries.count) 笔记录")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }

            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(LinearGradient(colors: [Pal.mint, Pal.amber, Pal.red], startPoint: .leading, endPoint: .trailing))
                        .frame(height: 6)
                        .frame(maxHeight: .infinity, alignment: .center)
                    Circle()
                        .fill(Pal.card)
                        .frame(width: 16, height: 16)
                        .overlay(Circle().stroke(Pal.mintDeep, lineWidth: 4))
                        .shadow(color: Color.black.opacity(0.15), radius: 3, x: 0, y: 1)
                        .offset(x: max(0, min(geo.size.width - 16, geo.size.width * CGFloat(markerRatio) - 8)))
                        .frame(maxHeight: .infinity, alignment: .center)
                }
            }
            .frame(height: 20)

            HStack {
                Text("4.0 节油")
                Spacer()
                Text("8.0 适中")
                Spacer()
                Text("12.0 偏高")
            }
            .font(.caption2)
            .foregroundStyle(.secondary)
        }
        .card2()
    }

    private var statsGrid: some View {
        LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
            statBox("平均油费", store.costPerKm.map { String(format: "%.2f", $0) } ?? "--", "元/km")
            statBox("累计油费", fmtMoney(store.totalCost), "")
            statBox("统计里程", String(format: "%.0f", store.spanKm), "km")
            statBox("累计加油", String(format: "%.1f", store.totalLiters), "L")
        }
    }

    private func statBox(_ title: String, _ value: String, _ unit: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.caption)
                .foregroundStyle(.secondary)
            HStack(alignment: .firstTextBaseline, spacing: 2) {
                Text(value)
                    .font(.system(size: 20, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                if !unit.isEmpty {
                    Text(unit)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(Pal.card)
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(Pal.stroke, lineWidth: 1))
    }

    // MARK: 趋势

    private var trendCard: some View {
        let items = store.consumptions
        let values = items.map { $0.value }
        let minV = values.min()
        let maxV = values.max()
        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("油耗变化趋势")
                    .font(.headline)
                Spacer()
                Pill(text: "\(items.count) 个样本", color: Pal.mintDeep)
            }
            Text("L/100km · 每次加油区间")
                .font(.caption2)
                .foregroundStyle(.secondary)
            if values.count >= 2 {
                SparkLine(values: values)
                HStack {
                    Text(minV.map { String(format: "最低 %.2f", $0) } ?? "")
                    Spacer()
                    Text(maxV.map { String(format: "最高 %.2f", $0) } ?? "")
                }
                .font(.caption2)
                .foregroundStyle(.secondary)
            } else {
                Text("至少记录 2 笔加油后，这里会生成油耗趋势曲线。")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .padding(.vertical, 24)
                    .frame(maxWidth: .infinity)
            }
        }
        .card2()
    }

    // MARK: 月度

    private var monthlyCard: some View {
        let months = store.monthlyCost(months: 6)
        let total = months.reduce(0) { $0 + $1.value }
        let avg = total / Double(max(months.count, 1))
        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("油费月度统计")
                    .font(.headline)
                Spacer()
                Pill(text: "月均 \(fmtMoney(avg))", color: Pal.blue)
            }
            Text("近 6 个月 · 实付金额")
                .font(.caption2)
                .foregroundStyle(.secondary)
            MiniBars(items: months, tint: Pal.blue, height: 86)
        }
        .card2()
    }

    // MARK: 记录列表

    private func consumptionMap() -> [UUID: Double] {
        var map: [UUID: Double] = [:]
        for item in store.consumptions {
            map[item.entry.id] = item.value
        }
        return map
    }

    private var listCard: some View {
        let map = consumptionMap()
        return VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("加油记录")
                    .font(.headline)
                Spacer()
                Text("共 \(store.entries.count) 笔 · 长按删除")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
            ForEach(Array(store.entries.reversed())) { entry in
                row(entry, consumption: map[entry.id])
                    .contextMenu {
                        Button("删除", role: .destructive) {
                            pendingDelete = entry
                        }
                    }
            }
        }
        .card2()
    }

    private func row(_ entry: FuelEntry, consumption: Double?) -> some View {
        HStack(alignment: .center, spacing: 10) {
            VStack(spacing: 0) {
                Text(dayText(entry.date))
                    .font(.system(size: 18, weight: .bold, design: .rounded))
                Text(monthText(entry.date))
                    .font(.system(size: 10))
                    .foregroundStyle(.secondary)
            }
            .frame(width: 34)

            VStack(alignment: .leading, spacing: 2) {
                Text(entry.station.isEmpty ? "未填写加油站" : entry.station)
                    .font(.footnote.weight(.semibold))
                    .lineLimit(1)
                Text(String(format: "%.0f km · %.1f L × ¥%.2f", entry.mileage, entry.liters, entry.price))
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
            }
            Spacer(minLength: 4)
            VStack(alignment: .trailing, spacing: 2) {
                Text(fmtMoney(entry.total))
                    .font(.footnote.weight(.bold))
                    .monospacedDigit()
                Text(consumption.map { String(format: "%.2f L/100km", $0) } ?? "--")
                    .font(.caption2)
                    .foregroundStyle(Pal.mintDeep)
                    .monospacedDigit()
            }
        }
        .padding(.vertical, 2)
    }

    private func dayText(_ date: Date) -> String {
        let f = DateFormatter()
        f.dateFormat = "dd"
        return f.string(from: date)
    }

    private func monthText(_ date: Date) -> String {
        let f = DateFormatter()
        f.dateFormat = "MM月"
        return f.string(from: date)
    }

    private var footer: some View {
        Text("口径：加权平均油耗 = 累计加油量（扣除首笔）÷ 统计里程 × 100；单次油耗 = 本次加油量 ÷（本次里程 − 上次里程）× 100。\n数据只保存在本机。")
            .font(.caption2)
            .foregroundStyle(.secondary)
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity)
            .padding(.top, 2)
    }
}

// MARK: - 记一笔

struct AddFuelSheet: View {
    @Environment(\.dismiss) private var dismiss
    @ObservedObject private var store = FuelStore.shared
    let latestMileage: Double?

    @State private var date = Date()
    @State private var mileageText = ""
    @State private var litersText = ""
    @State private var priceText = ""
    @State private var station = ""
    @State private var errorText: String?

    private var mileageValue: Double? { Double(mileageText.trimmingCharacters(in: .whitespaces)) }
    private var litersValue: Double? { Double(litersText.trimmingCharacters(in: .whitespaces)) }
    private var priceValue: Double? { Double(priceText.trimmingCharacters(in: .whitespaces)) }

    private var totalValue: Double { (litersValue ?? 0) * (priceValue ?? 0) }

    private var canSave: Bool {
        (mileageValue ?? 0) > 0 && (litersValue ?? 0) > 0 && (priceValue ?? 0) > 0
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 12) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("日期")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        DatePicker("", selection: $date, displayedComponents: .date)
                            .labelsHidden()
                    }
                    .padding(14)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Pal.inset)
                    .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))

                    numField("里程表读数", "例如 51234", $mileageText, unit: "km")
                    numField("加油量", "例如 42.5", $litersText, unit: "L")
                    numField("单价", "例如 7.85", $priceText, unit: "元/L")

                    VStack(alignment: .leading, spacing: 4) {
                        Text("加油站（可选）")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        TextField("例如 中国石化", text: $station)
                            .font(.system(size: 16, weight: .medium))
                    }
                    .padding(14)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Pal.inset)
                    .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))

                    HStack {
                        Text("本次金额")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                        Spacer()
                        Text(fmtMoney(totalValue))
                            .font(.system(size: 22, weight: .bold, design: .rounded))
                            .foregroundStyle(Pal.mintDeep)
                            .monospacedDigit()
                    }
                    .padding(.horizontal, 4)

                    if let errorText = errorText {
                        Text(errorText)
                            .font(.footnote)
                            .foregroundStyle(Pal.red)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }

                    Button(action: save) {
                        Text("保存记录")
                            .font(.headline)
                            .foregroundStyle(Color.white)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 14)
                            .background(canSave ? Pal.mintDeep : Color.gray.opacity(0.4))
                            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                    }
                    .buttonStyle(.plain)
                    .disabled(!canSave)
                    .padding(.top, 4)
                }
                .padding(16)
            }
            .background(Pal.bg.ignoresSafeArea())
            .navigationTitle("记一笔加油")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("取消") { dismiss() }
                }
            }
            .onAppear {
                if mileageText.isEmpty, let m = latestMileage {
                    mileageText = String(format: "%.0f", m)
                }
            }
        }
    }

    private func numField(_ title: String, _ placeholder: String, _ text: Binding<String>, unit: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.caption)
                .foregroundStyle(.secondary)
            HStack {
                TextField(placeholder, text: text)
                    .keyboardType(.decimalPad)
                    .font(.system(size: 18, weight: .semibold, design: .rounded))
                Text(unit)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Pal.inset)
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    private func save() {
        guard let m = mileageValue, let l = litersValue, let p = priceValue else { return }
        if let last = store.entries.last, m < last.mileage {
            errorText = "里程不能小于上一笔（\(Int(last.mileage)) km）"
            return
        }
        let name = station.trimmingCharacters(in: .whitespacesAndNewlines)
        store.add(FuelEntry(date: date, mileage: m, liters: l, price: p, station: name))
        dismiss()
    }
}
