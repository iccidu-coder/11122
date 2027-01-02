import SwiftUI

// MARK: - 车身颜色

enum CarPaint: String, CaseIterable, Identifiable {
    case obsidian
    case graphite
    case silver
    case pearl
    case blue
    case red
    case green
    case champagne

    var id: String { rawValue }

    var name: String {
        switch self {
        case .obsidian: return "曜石黑"
        case .graphite: return "星空灰"
        case .silver: return "钛银灰"
        case .pearl: return "珍珠白"
        case .blue: return "骑士蓝"
        case .red: return "赤焰红"
        case .green: return "松石绿"
        case .champagne: return "香槟金"
        }
    }

    /// 3D 车身明暗着色用的三档色（亮部 / 基色 / 暗部）。
    /// 曜石黑为默认黑色：基色很暗，把亮度留给顶部高光与镜面反射。
    var rgb: (light: RGBColor, base: RGBColor, dark: RGBColor) {
        switch self {
        case .obsidian:
            return (RGBColor(r: 0.32, g: 0.345, b: 0.39), RGBColor(r: 0.125, g: 0.135, b: 0.155), RGBColor(r: 0.045, g: 0.05, b: 0.06))
        case .graphite:
            return (RGBColor(r: 0.50, g: 0.53, b: 0.57), RGBColor(r: 0.30, g: 0.33, b: 0.37), RGBColor(r: 0.15, g: 0.17, b: 0.20))
        case .silver:
            return (RGBColor(r: 0.90, g: 0.92, b: 0.95), RGBColor(r: 0.64, g: 0.69, b: 0.74), RGBColor(r: 0.40, g: 0.45, b: 0.50))
        case .pearl:
            return (RGBColor(r: 1.00, g: 1.00, b: 1.00), RGBColor(r: 0.86, g: 0.89, b: 0.92), RGBColor(r: 0.60, g: 0.65, b: 0.72))
        case .blue:
            return (RGBColor(r: 0.42, g: 0.62, b: 0.94), RGBColor(r: 0.14, g: 0.36, b: 0.72), RGBColor(r: 0.06, g: 0.18, b: 0.42))
        case .red:
            return (RGBColor(r: 0.95, g: 0.40, b: 0.35), RGBColor(r: 0.70, g: 0.14, b: 0.13), RGBColor(r: 0.38, g: 0.06, b: 0.06))
        case .green:
            return (RGBColor(r: 0.38, g: 0.70, b: 0.56), RGBColor(r: 0.12, g: 0.42, b: 0.30), RGBColor(r: 0.05, g: 0.22, b: 0.16))
        case .champagne:
            return (RGBColor(r: 0.95, g: 0.88, b: 0.72), RGBColor(r: 0.78, g: 0.68, b: 0.48), RGBColor(r: 0.48, g: 0.40, b: 0.26))
        }
    }

    var light: Color { rgb.light.color }
    var base: Color { rgb.base.color }
    var dark: Color { rgb.dark.color }
}

// MARK: - 车牌徽标

struct PlateBadge: View {
    let text: String

    private var isNewEnergy: Bool {
        text.count >= 8
    }

    private var gradient: LinearGradient {
        if isNewEnergy {
            return LinearGradient(
                colors: [Color(red: 0.42, green: 0.80, blue: 0.45), Color(red: 0.16, green: 0.62, blue: 0.42)],
                startPoint: .top,
                endPoint: .bottom
            )
        }
        return LinearGradient(
            colors: [Color(red: 0.16, green: 0.44, blue: 0.90), Color(red: 0.07, green: 0.30, blue: 0.74)],
            startPoint: .top,
            endPoint: .bottom
        )
    }

    var body: some View {
        Text(text)
            .font(.system(size: 12, weight: .bold, design: .rounded))
            .tracking(0.6)
            .foregroundStyle(Color.white)
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            .padding(.horizontal, 9)
            .padding(.vertical, 4)
            .background(gradient)
            .clipShape(RoundedRectangle(cornerRadius: 5, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 5, style: .continuous)
                    .stroke(Color.white.opacity(0.55), lineWidth: 1)
            )
    }
}

// MARK: - 车辆外观设置（页面，也是「设置」里的一个独立选项）

struct VehicleLookPage: View {
    @EnvironmentObject var model: AppModel
    @Environment(\.dismiss) private var dismiss
    @State private var plateInput = ""
    @State private var saved = false

    private let paintColumns = Array(repeating: GridItem(.flexible(), spacing: 10), count: 4)

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                // 预览（3D，可左右拖动旋转）
                VStack(spacing: 8) {
                    CarShowcaseView(paint: model.paint, initialYaw: 26)
                        .frame(height: 168)
                        .frame(maxWidth: .infinity)
                    Text("哈弗 H6 · 第三代")
                        .font(.system(size: 13, weight: .bold, design: .rounded))
                    HStack(spacing: 8) {
                        if model.plate.isEmpty {
                            Text("未设置车牌").font(.caption2).foregroundStyle(.secondary)
                        } else {
                            PlateBadge(text: model.plate)
                        }
                        Text(model.paint.name)
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                    HStack(spacing: 5) {
                        Image(systemName: "hand.draw.fill")
                        Text("左右滑动旋转车辆 · 松手带惯性")
                    }
                    .font(.system(size: 10))
                    .foregroundStyle(.secondary)
                }
                .padding(.vertical, 14)
                .frame(maxWidth: .infinity)
                .background(
                    LinearGradient(
                        colors: [Pal.mint.opacity(0.10), Pal.inset],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
                .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).stroke(Pal.stroke, lineWidth: 1))

                // 车身颜色
                Text("车身颜色（点选立即生效）")
                    .font(.headline)
                LazyVGrid(columns: paintColumns, spacing: 12) {
                    ForEach(CarPaint.allCases) { p in
                        paintSwatch(p)
                    }
                }

                // 车牌号
                Text("车牌号")
                    .font(.headline)
                VStack(alignment: .leading, spacing: 8) {
                    TextField("例如 皖A·D12345（留空则不显示）", text: $plateInput)
                        .textInputAutocapitalization(.characters)
                        .autocorrectionDisabled()
                        .font(.system(size: 17, weight: .semibold, design: .rounded))
                        .padding(14)
                        .background(Pal.inset)
                        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                    Text("蓝牌 / 绿牌外观自动识别（8 位按新能源绿牌样式显示）。车牌与颜色仅保存在本机，按车辆 VIN 分别记住。")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }

                Button {
                    model.setPlate(plateInput)
                    saved = true
                    showSavedHint()
                } label: {
                    Text(saved ? "已保存，点这里返回" : "保存车牌")
                        .font(.headline)
                        .foregroundStyle(Color.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                        .background(Pal.mintDeep)
                        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                }
                .buttonStyle(.plain)

                if saved {
                    Button {
                        dismiss()
                    } label: {
                        Text("返回上一页")
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(Pal.mintDeep)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                            .background(Pal.mintSoft)
                            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(16)
            .padding(.bottom, 30)
        }
        .background(Pal.bg.ignoresSafeArea())
        .navigationTitle("车辆外观")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            plateInput = model.plate
        }
    }

    private func showSavedHint() {
        // 颜色已实时生效；车牌保存后给个轻提示
    }

    private func paintSwatch(_ p: CarPaint) -> some View {
        let selected = model.paintId == p.rawValue
        return Button {
            withAnimation(.easeInOut(duration: 0.15)) {
                model.setPaint(p.rawValue)
            }
        } label: {
            VStack(spacing: 6) {
                ZStack {
                    Circle()
                        .fill(
                            LinearGradient(
                                colors: [p.light, p.base, p.dark],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .frame(width: 44, height: 44)
                    Circle()
                        .stroke(selected ? Pal.mintDeep : Pal.stroke, lineWidth: selected ? 3 : 1)
                        .frame(width: 44, height: 44)
                    if selected {
                        Image(systemName: "checkmark")
                            .font(.system(size: 13, weight: .heavy))
                            .foregroundStyle(p == .pearl || p == .silver || p == .champagne ? Color.black : Color.white)
                    }
                }
                Text(p.name)
                    .font(.system(size: 11, weight: selected ? .semibold : .regular))
                    .foregroundStyle(selected ? Color.primary : Color.secondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .frame(maxWidth: .infinity)
        }
        .buttonStyle(.plain)
    }
}

/// 以弹层形式打开车辆外观（仅用于没有导航栈的入口，如车况页）
struct VehicleLookSheet: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            VehicleLookPage()
                .toolbar {
                    ToolbarItem(placement: .navigationBarLeading) {
                        Button("关闭") { dismiss() }
                    }
                }
        }
    }
}
