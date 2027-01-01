import SwiftUI

// MARK: - 主题色

enum Theme {
    static let blue = Color.blue
    static let indigo = Color(red: 0.32, green: 0.36, blue: 0.90)
    static let teal = Color(red: 0.10, green: 0.62, blue: 0.62)
    static let orange = Color.orange
    static let red = Color.red
    static let green = Color(red: 0.16, green: 0.68, blue: 0.38)
    static let cyan = Color.cyan
}

extension View {
    /// 圆角卡片容器
    func card(padding: CGFloat = 16) -> some View {
        self
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color(uiColor: .secondarySystemGroupedBackground))
            .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
    }
}

/// 分组标题行（标题 + 右侧可选说明）
struct SectionHeader: View {
    let title: String
    var systemImage: String?
    var trailing: String?

    var body: some View {
        HStack(spacing: 6) {
            if let systemImage = systemImage {
                Image(systemName: systemImage)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Theme.blue)
            }
            Text(title)
                .font(.headline)
            Spacer(minLength: 0)
            if let trailing = trailing, !trailing.isEmpty {
                Text(trailing)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.horizontal, 4)
    }
}

/// 彩色圆角图标底
struct IconBadge: View {
    let systemImage: String
    var tint: Color = Theme.blue
    var size: CGFloat = 34

    var body: some View {
        Image(systemName: systemImage)
            .font(.system(size: size * 0.44, weight: .semibold))
            .foregroundStyle(tint)
            .frame(width: size, height: size)
            .background(tint.opacity(0.14))
            .clipShape(RoundedRectangle(cornerRadius: size * 0.30, style: .continuous))
    }
}

/// 通用动作按钮
struct ActionButton: View {
    let title: String
    let systemImage: String
    var tint: Color = .accentColor
    var filled: Bool = false
    var disabled: Bool = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                Image(systemName: systemImage)
                Text(title)
                    .lineLimit(1)
                    .minimumScaleFactor(0.65)
            }
            .font(.subheadline.weight(.semibold))
            .frame(maxWidth: .infinity)
            .padding(.vertical, 13)
            .padding(.horizontal, 6)
            .foregroundStyle(filled ? Color.white : tint)
            .background(filled ? tint : tint.opacity(0.13))
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            .shadow(color: filled ? tint.opacity(0.28) : Color.clear, radius: 6, x: 0, y: 3)
        }
        .buttonStyle(.plain)
        .disabled(disabled)
        .opacity(disabled ? 0.45 : 1)
    }
}

/// 小状态胶囊
struct Pill: View {
    let text: String
    let systemImage: String
    let color: Color

    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: systemImage).font(.caption2)
            Text(text).font(.caption.weight(.medium))
        }
        .foregroundStyle(color)
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(color.opacity(0.14))
        .clipShape(Capsule())
    }
}

/// 车况数值格子
struct StatusTile: View {
    let title: String
    let value: String
    let systemImage: String
    var tint: Color = .primary
    var alert: Bool = false

    var body: some View {
        HStack(alignment: .center, spacing: 10) {
            IconBadge(systemImage: systemImage, tint: alert ? Theme.red : tint, size: 32)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                Text(value)
                    .font(.subheadline.weight(.semibold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                    .foregroundStyle(alert ? Theme.red : Color.primary)
                    .monospacedDigit()
            }
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(10)
        .background(Color(uiColor: .tertiarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
    }
}

/// 开/关 状态小贴片
struct StateChip: View {
    let title: String
    let isOn: Bool?
    var onText: String = "开"
    var offText: String = "关"

    private var text: String {
        if let on = isOn { return on ? onText : offText }
        return "未知"
    }

    private var textColor: Color {
        if isOn == true { return Theme.orange }
        return Color.secondary
    }

    private var chipBackground: Color {
        if isOn == true { return Theme.orange.opacity(0.12) }
        return Color(uiColor: .tertiarySystemGroupedBackground)
    }

    private var dotColor: Color {
        if isOn == true { return Theme.orange }
        return Color.gray.opacity(0.45)
    }

    var body: some View {
        HStack(spacing: 4) {
            Circle()
                .fill(dotColor)
                .frame(width: 6, height: 6)
            Text(title).font(.caption2)
            Spacer(minLength: 0)
            Text(text).font(.caption2.weight(.semibold))
        }
        .foregroundStyle(textColor)
        .padding(.horizontal, 8)
        .padding(.vertical, 6)
        .background(chipBackground)
        .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
    }
}

/// 带标题的控制分组卡片
struct ControlCard<Content: View>: View {
    let title: String
    let systemImage: String
    let content: Content

    init(title: String, systemImage: String, @ViewBuilder content: () -> Content) {
        self.title = title
        self.systemImage = systemImage
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                IconBadge(systemImage: systemImage, tint: Theme.blue, size: 28)
                Text(title)
                    .font(.headline)
                Spacer(minLength: 0)
            }
            content
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(Color(uiColor: .secondarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
    }
}

/// 进度条（油量等）
struct GaugeBar: View {
    let value: Double
    var total: Double = 8
    var tint: Color = Theme.orange

    private var ratio: Double {
        guard total > 0 else { return 0 }
        return max(0, min(1, value / total))
    }

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                RoundedRectangle(cornerRadius: 4)
                    .fill(Color.primary.opacity(0.08))
                RoundedRectangle(cornerRadius: 4)
                    .fill(tint)
                    .frame(width: max(6, geo.size.width * CGFloat(ratio)))
            }
        }
        .frame(height: 8)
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

/// 数值格式化：整数不带小数，非整数保留 1 位
func fmtNum(_ value: Double?, unit: String) -> String {
    guard let v = value else { return "--" }
    if v == v.rounded() {
        return "\(Int(v)) \(unit)"
    }
    return String(format: "%.1f %@", v, unit)
}

func fmtInt(_ value: Double?) -> String {
    guard let v = value else { return "--" }
    return String(format: "%.0f", v)
}
