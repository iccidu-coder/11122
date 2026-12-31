import SwiftUI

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
                    .minimumScaleFactor(0.7)
            }
            .font(.subheadline.weight(.semibold))
            .frame(maxWidth: .infinity)
            .padding(.vertical, 12)
            .padding(.horizontal, 6)
            .foregroundStyle(filled ? Color.white : tint)
            .background(filled ? tint : tint.opacity(0.14))
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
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

/// 车况数值方块
struct StatusTile: View {
    let title: String
    let value: String
    let systemImage: String
    var tint: Color = .primary
    var alert: Bool = false

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 4) {
                Image(systemName: systemImage).font(.caption)
                Text(title).font(.caption)
            }
            .foregroundStyle(.secondary)
            Text(value)
                .font(.headline)
                .lineLimit(1)
                .minimumScaleFactor(0.65)
                .foregroundStyle(alert ? Color.red : tint)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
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
        isOn == true ? .orange : .secondary
    }

    var body: some View {
        HStack(spacing: 4) {
            Circle()
                .fill(isOn == true ? Color.orange : Color.gray.opacity(0.5))
                .frame(width: 6, height: 6)
            Text(title).font(.caption2)
            Text(text).font(.caption2.weight(.semibold))
        }
        .foregroundStyle(textColor)
        .padding(.horizontal, 8)
        .padding(.vertical, 5)
        .frame(maxWidth: .infinity)
        .background(Color(uiColor: .tertiarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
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
            Label(title, systemImage: systemImage)
                .font(.headline)
            content
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .background(Color(uiColor: .secondarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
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
                .background(Color.black.opacity(0.85))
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
