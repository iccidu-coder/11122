import SwiftUI
import UIKit

// MARK: - 配色（浅色为主，自动适配深色）

extension Color {
    static func dyn(light: UIColor, dark: UIColor) -> Color {
        Color(uiColor: UIColor { trait in
            trait.userInterfaceStyle == .dark ? dark : light
        })
    }
}

enum Pal {
    static let bg = Color.dyn(
        light: UIColor(red: 0.945, green: 0.961, blue: 0.973, alpha: 1),
        dark: UIColor(red: 0.055, green: 0.071, blue: 0.086, alpha: 1)
    )
    static let card = Color.dyn(
        light: .white,
        dark: UIColor(red: 0.110, green: 0.137, blue: 0.161, alpha: 1)
    )
    static let inset = Color.dyn(
        light: UIColor(red: 0.953, green: 0.965, blue: 0.976, alpha: 1),
        dark: UIColor(red: 0.165, green: 0.196, blue: 0.224, alpha: 1)
    )
    static let stroke = Color.dyn(
        light: UIColor(red: 0.07, green: 0.13, blue: 0.18, alpha: 0.06),
        dark: UIColor(white: 1, alpha: 0.07)
    )
    /// 主色：薄荷青
    static let mint = Color(red: 0.122, green: 0.784, blue: 0.710)
    static let mintDeep = Color.dyn(
        light: UIColor(red: 0.031, green: 0.580, blue: 0.525, alpha: 1),
        dark: UIColor(red: 0.243, green: 0.863, blue: 0.796, alpha: 1)
    )
    static let mintSoft = Color.dyn(
        light: UIColor(red: 0.878, green: 0.969, blue: 0.949, alpha: 1),
        dark: UIColor(red: 0.082, green: 0.184, blue: 0.169, alpha: 1)
    )
    static let amber = Color(red: 0.902, green: 0.557, blue: 0.153)
    static let red = Color(red: 0.886, green: 0.294, blue: 0.278)
    static let blue = Color(red: 0.196, green: 0.494, blue: 0.949)
    static let indigo = Color(red: 0.369, green: 0.388, blue: 0.875)
    static let purple = Color(red: 0.565, green: 0.372, blue: 0.902)
    static let orange = Color(red: 0.949, green: 0.467, blue: 0.114)
}

// MARK: - 卡片容器

struct CardModifier: ViewModifier {
    var padding: CGFloat = 16
    var radius: CGFloat = 22

    func body(content: Content) -> some View {
        content
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Pal.card)
            .clipShape(RoundedRectangle(cornerRadius: radius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .stroke(Pal.stroke, lineWidth: 1)
            )
            .shadow(color: Color.black.opacity(0.05), radius: 12, x: 0, y: 5)
    }
}

extension View {
    func card2(padding: CGFloat = 16, radius: CGFloat = 22) -> some View {
        modifier(CardModifier(padding: padding, radius: radius))
    }
}

// MARK: - 通用小组件

/// 彩色圆角图标块
struct IconBadge: View {
    let systemImage: String
    var tint: Color = Pal.mintDeep
    var size: CGFloat = 34
    var filled: Bool = false

    var body: some View {
        Image(systemName: systemImage)
            .font(.system(size: size * 0.44, weight: .semibold))
            .foregroundStyle(filled ? Color.white : tint)
            .frame(width: size, height: size)
            .background(filled ? tint : tint.opacity(0.12))
            .clipShape(RoundedRectangle(cornerRadius: size * 0.30, style: .continuous))
    }
}

/// 小胶囊标签
struct Pill: View {
    let text: String
    var systemImage: String? = nil
    var color: Color = Pal.mintDeep
    var filled: Bool = false

    var body: some View {
        HStack(spacing: 4) {
            if let systemImage = systemImage {
                Image(systemName: systemImage).font(.system(size: 10, weight: .semibold))
            }
            Text(text).font(.caption2.weight(.semibold)).lineLimit(1)
        }
        .foregroundStyle(filled ? Color.white : color)
        .padding(.horizontal, 9)
        .padding(.vertical, 5)
        .background(filled ? color : color.opacity(0.12))
        .clipShape(Capsule())
    }
}

/// 章节标题
struct SectionHeader: View {
    let title: String
    var trailing: String? = nil

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(title)
                .font(.system(size: 18, weight: .bold))
            Spacer(minLength: 8)
            if let trailing = trailing, !trailing.isEmpty {
                Text(trailing)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.horizontal, 4)
    }
}

/// 远控宫格按钮（图标 + 标题 + 副标题）
struct ActionTile: View {
    let title: String
    var subtitle: String? = nil
    let icon: String
    var tint: Color = Pal.mintDeep
    var highlighted: Bool = false
    var disabled: Bool = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 6) {
                IconBadge(systemImage: icon, tint: tint, size: 38, filled: highlighted)
                Text(title)
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(Color.primary)
                    .lineLimit(1)
                if let subtitle = subtitle, !subtitle.isEmpty {
                    Text(subtitle)
                        .font(.system(size: 10))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                }
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 12)
            .padding(.horizontal, 4)
            .background(Pal.card)
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .stroke(highlighted ? tint.opacity(0.45) : Pal.stroke, lineWidth: 1)
            )
            .shadow(color: Color.black.opacity(0.04), radius: 8, x: 0, y: 3)
        }
        .buttonStyle(.plain)
        .disabled(disabled)
        .opacity(disabled ? 0.45 : 1)
    }
}

/// 大号主要按钮（用于 闭锁 / 解锁）
struct BigActionButton: View {
    let title: String
    let subtitle: String
    let icon: String
    var tint: Color = Pal.mintDeep
    var highlighted: Bool = false
    var disabled: Bool = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 8) {
                IconBadge(systemImage: icon, tint: tint, size: 38, filled: highlighted)
                Spacer(minLength: 6)
                Text(title)
                    .font(.system(size: 19, weight: .bold))
                    .foregroundStyle(Color.primary)
                Text(subtitle)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity, minHeight: 104, alignment: .leading)
            .padding(14)
            .background(highlighted ? tint.opacity(0.10) : Pal.card)
            .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .stroke(highlighted ? tint.opacity(0.55) : Pal.stroke, lineWidth: highlighted ? 1.5 : 1)
            )
            .shadow(color: Color.black.opacity(0.04), radius: 10, x: 0, y: 4)
        }
        .buttonStyle(.plain)
        .disabled(disabled)
        .opacity(disabled ? 0.45 : 1)
    }
}

/// 数值小格（标题 / 数值 + 单位）
struct StatCell: View {
    let title: String
    let value: String
    var unit: String? = nil
    var tint: Color = Color.primary

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title)
                .font(.caption2)
                .foregroundStyle(.secondary)
            HStack(alignment: .firstTextBaseline, spacing: 2) {
                Text(value)
                    .font(.system(size: 17, weight: .bold, design: .rounded))
                    .foregroundStyle(tint)
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                if let unit = unit, !unit.isEmpty {
                    Text(unit)
                        .font(.system(size: 10))
                        .foregroundStyle(.secondary)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// 状态小贴片
struct StateChip: View {
    let title: String
    let isOn: Bool?
    var onText: String = "开"
    var offText: String = "关"

    private var text: String {
        if let on = isOn { return on ? onText : offText }
        return "未知"
    }

    private var tint: Color {
        if isOn == true { return Pal.amber }
        return Color.secondary
    }

    private var dot: Color {
        if isOn == true { return Pal.amber }
        return Color.gray.opacity(0.45)
    }

    var body: some View {
        HStack(spacing: 4) {
            Circle().fill(dot).frame(width: 6, height: 6)
            Text(title).font(.system(size: 11))
            Spacer(minLength: 0)
            Text(text).font(.system(size: 11, weight: .semibold))
        }
        .foregroundStyle(tint)
        .padding(.horizontal, 8)
        .padding(.vertical, 6)
        .background(isOn == true ? Pal.amber.opacity(0.10) : Pal.inset)
        .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
    }
}

/// 提示条（错误 / 警告）
struct Banner: View {
    let text: String
    var icon: String = "exclamationmark.triangle.fill"
    var tint: Color = Pal.amber

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: icon).font(.subheadline)
            Text(text)
                .font(.footnote)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .foregroundStyle(tint)
        .padding(12)
        .background(tint.opacity(0.10))
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
    }
}

/// 底部轻提示
struct ToastView: View {
    let text: String?

    var body: some View {
        if let text = text, !text.isEmpty {
            Text(text)
                .font(.footnote.weight(.medium))
                .foregroundStyle(.white)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
                .background(Color.black.opacity(0.86))
                .clipShape(Capsule())
                .padding(.horizontal, 24)
                .padding(.bottom, 14)
                .transition(.move(edge: .bottom).combined(with: .opacity))
        }
    }
}

/// 顶部两步加/减控件（温度、运行时长）
struct StepControl: View {
    let title: String
    let valueText: String
    var unit: String? = nil
    var canMinus: Bool = true
    var canPlus: Bool = true
    let onMinus: () -> Void
    let onPlus: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.caption)
                .foregroundStyle(.secondary)
            HStack(spacing: 10) {
                stepButton(icon: "minus", enabled: canMinus, action: onMinus)
                Spacer(minLength: 4)
                HStack(alignment: .firstTextBaseline, spacing: 2) {
                    Text(valueText)
                        .font(.system(size: 20, weight: .bold, design: .rounded))
                        .monospacedDigit()
                    if let unit = unit {
                        Text(unit).font(.caption2).foregroundStyle(.secondary)
                    }
                }
                Spacer(minLength: 4)
                stepButton(icon: "plus", enabled: canPlus, action: onPlus)
            }
        }
    }

    private func stepButton(icon: String, enabled: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: 14, weight: .bold))
                .foregroundStyle(enabled ? Color.primary : Color.gray.opacity(0.4))
                .frame(width: 36, height: 36)
                .background(Pal.inset)
                .clipShape(Circle())
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
    }
}

/// 环形进度（油量 / 电瓶）
struct RingGauge: View {
    let ratio: Double
    var tint: Color = Pal.mint
    var title: String
    var subtitle: String? = nil
    var size: CGFloat = 86

    private var clamped: Double { max(0, min(1, ratio)) }

    var body: some View {
        ZStack {
            Circle()
                .stroke(Pal.inset, lineWidth: 9)
            Circle()
                .trim(from: 0, to: CGFloat(clamped))
                .stroke(tint, style: StrokeStyle(lineWidth: 9, lineCap: .round))
                .rotationEffect(.degrees(-90))
            VStack(spacing: 1) {
                Text(title)
                    .font(.system(size: 18, weight: .bold, design: .rounded))
                    .monospacedDigit()
                if let subtitle = subtitle {
                    Text(subtitle).font(.system(size: 9)).foregroundStyle(.secondary)
                }
            }
        }
        .frame(width: size, height: size)
    }
}

/// 折线趋势图
struct SparkLine: View {
    let values: [Double]
    var tint: Color = Pal.mint

    var body: some View {
        GeometryReader { geo in
            let w = max(geo.size.width, 1)
            let h = max(geo.size.height, 1)
            let minV = values.min() ?? 0
            let maxV = values.max() ?? 1
            let span = max(maxV - minV, 0.0001)
            let pts: [CGPoint] = values.enumerated().map { idx, v in
                let x = values.count > 1 ? CGFloat(idx) / CGFloat(values.count - 1) * w : w / 2
                let y = h - 8 - CGFloat((v - minV) / span) * (h - 16)
                return CGPoint(x: x, y: y)
            }
            ZStack {
                if pts.count > 1 {
                    Path { p in
                        p.move(to: CGPoint(x: pts[0].x, y: h))
                        for pt in pts { p.addLine(to: pt) }
                        p.addLine(to: CGPoint(x: pts[pts.count - 1].x, y: h))
                        p.closeSubpath()
                    }
                    .fill(tint.opacity(0.10))
                    Path { p in
                        p.move(to: pts[0])
                        for pt in pts.dropFirst() { p.addLine(to: pt) }
                    }
                    .stroke(tint, style: StrokeStyle(lineWidth: 2.2, lineCap: .round, lineJoin: .round))
                }
                if let last = pts.last {
                    Path { p in
                        p.addEllipse(in: CGRect(x: last.x - 4, y: last.y - 4, width: 8, height: 8))
                    }
                    .fill(tint)
                }
            }
            .frame(width: w, height: h)
        }
        .frame(height: 120)
    }
}

/// 柱状图
struct MiniBars: View {
    let items: [(label: String, value: Double)]
    var tint: Color = Pal.mint
    var height: CGFloat = 88

    private var maxValue: Double {
        max(items.map { $0.value }.max() ?? 0, 0.0001)
    }

    var body: some View {
        HStack(alignment: .bottom, spacing: 8) {
            ForEach(Array(items.enumerated()), id: \.offset) { _, item in
                VStack(spacing: 5) {
                    ZStack(alignment: .bottom) {
                        RoundedRectangle(cornerRadius: 5)
                            .fill(Pal.inset)
                        RoundedRectangle(cornerRadius: 5)
                            .fill(tint)
                            .frame(height: item.value > 0 ? max(5, height * CGFloat(item.value / maxValue)) : 0)
                    }
                    .frame(height: height)
                    Text(item.label)
                        .font(.system(size: 10))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                .frame(maxWidth: .infinity)
            }
        }
    }
}

/// 数值格式化
func fmtNum(_ value: Double?, unit: String) -> String {
    guard let v = value else { return "--" }
    if v == v.rounded() {
        return "\(Int(v)) \(unit)"
    }
    return String(format: "%.1f %@", v, unit)
}

func fmtMoney(_ value: Double) -> String {
    String(format: "¥%.2f", value)
}
