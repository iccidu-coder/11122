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

    var light: Color {
        switch self {
        case .obsidian: return Color(red: 0.38, green: 0.41, blue: 0.46)
        case .graphite: return Color(red: 0.50, green: 0.53, blue: 0.57)
        case .silver: return Color(red: 0.87, green: 0.90, blue: 0.93)
        case .pearl: return Color(red: 1.00, green: 1.00, blue: 1.00)
        case .blue: return Color(red: 0.38, green: 0.60, blue: 0.93)
        case .red: return Color(red: 0.92, green: 0.38, blue: 0.34)
        case .green: return Color(red: 0.36, green: 0.68, blue: 0.54)
        case .champagne: return Color(red: 0.94, green: 0.87, blue: 0.71)
        }
    }

    var base: Color {
        switch self {
        case .obsidian: return Color(red: 0.17, green: 0.19, blue: 0.22)
        case .graphite: return Color(red: 0.33, green: 0.36, blue: 0.40)
        case .silver: return Color(red: 0.66, green: 0.71, blue: 0.76)
        case .pearl: return Color(red: 0.88, green: 0.91, blue: 0.94)
        case .blue: return Color(red: 0.14, green: 0.36, blue: 0.72)
        case .red: return Color(red: 0.70, green: 0.14, blue: 0.13)
        case .green: return Color(red: 0.12, green: 0.42, blue: 0.30)
        case .champagne: return Color(red: 0.78, green: 0.68, blue: 0.48)
        }
    }

    var dark: Color {
        switch self {
        case .obsidian: return Color(red: 0.07, green: 0.08, blue: 0.10)
        case .graphite: return Color(red: 0.18, green: 0.20, blue: 0.23)
        case .silver: return Color(red: 0.44, green: 0.49, blue: 0.54)
        case .pearl: return Color(red: 0.66, green: 0.71, blue: 0.77)
        case .blue: return Color(red: 0.07, green: 0.20, blue: 0.45)
        case .red: return Color(red: 0.42, green: 0.07, blue: 0.07)
        case .green: return Color(red: 0.05, green: 0.24, blue: 0.17)
        case .champagne: return Color(red: 0.52, green: 0.44, blue: 0.28)
        }
    }
}

// MARK: - 侧视 SUV 插画（Canvas 矢量绘制，可换车身颜色）

struct CarArtView: View {
    var paint: CarPaint = .obsidian

    var body: some View {
        Canvas { context, size in
            let designW: CGFloat = 340
            let designH: CGFloat = 150
            let s = min(size.width / designW, size.height / designH)
            let ox = (size.width - designW * s) / 2
            let oy = (size.height - designH * s) / 2
            context.translateBy(x: ox, y: oy)
            context.scaleBy(x: s, y: s)

            draw(in: &context)
        }
        .aspectRatio(340.0 / 150.0, contentMode: .fit)
    }

    private func draw(in ctx: inout GraphicsContext) {
        // 地面投影
        let ground = Path(ellipseIn: CGRect(x: 30, y: 124, width: 280, height: 18))
        ctx.fill(ground, with: .color(Color.black.opacity(0.20)))

        // 车底阴影
        let under = Path(roundedRect: CGRect(x: 34, y: 108, width: 274, height: 10), cornerRadius: 5)
        ctx.fill(under, with: .color(Color.black.opacity(0.30)))

        // 车身主体
        let body = bodyPath()
        ctx.fill(body, with: .linearGradient(
            Gradient(colors: [paint.light, paint.base, paint.dark]),
            startPoint: CGPoint(x: 170, y: 22),
            endPoint: CGPoint(x: 170, y: 124)
        ))

        // 车身上部高光（引擎盖 + 车顶）
        let topGlow = topHighlightPath()
        ctx.fill(topGlow, with: .linearGradient(
            Gradient(colors: [Color.white.opacity(0.34), Color.white.opacity(0.0)]),
            startPoint: CGPoint(x: 170, y: 24),
            endPoint: CGPoint(x: 170, y: 70)
        ))

        // 腰线阴影（车身下沿）
        let rocker = Path { p in
            p.move(to: CGPoint(x: 34, y: 104))
            p.addQuadCurve(to: CGPoint(x: 316, y: 102), control: CGPoint(x: 175, y: 112))
        }
        ctx.stroke(rocker, with: .color(Color.black.opacity(0.28)), style: StrokeStyle(lineWidth: 3, lineCap: .round))

        // 车窗玻璃
        let glass = glassPath()
        ctx.fill(glass, with: .linearGradient(
            Gradient(colors: [
                Color(red: 0.22, green: 0.30, blue: 0.40),
                Color(red: 0.08, green: 0.12, blue: 0.17)
            ]),
            startPoint: CGPoint(x: 120, y: 30),
            endPoint: CGPoint(x: 250, y: 70)
        ))
        ctx.stroke(glass, with: .color(Color.white.opacity(0.22)), lineWidth: 1.2)

        // 玻璃反光
        let shine = Path { p in
            p.move(to: CGPoint(x: 142, y: 40))
            p.addLine(to: CGPoint(x: 162, y: 36))
            p.addLine(to: CGPoint(x: 132, y: 66))
            p.addLine(to: CGPoint(x: 118, y: 66))
            p.closeSubpath()
        }
        ctx.fill(shine, with: .color(Color.white.opacity(0.10)))

        // 车门缝
        let seam = Path { p in
            p.move(to: CGPoint(x: 180, y: 70))
            p.addQuadCurve(to: CGPoint(x: 178, y: 100), control: CGPoint(x: 182, y: 86))
            p.move(to: CGPoint(x: 236, y: 70))
            p.addQuadCurve(to: CGPoint(x: 238, y: 100), control: CGPoint(x: 234, y: 86))
        }
        ctx.stroke(seam, with: .color(Color.black.opacity(0.22)), lineWidth: 1.2)

        // 门把手
        let handle1 = Path(roundedRect: CGRect(x: 188, y: 78, width: 20, height: 5), cornerRadius: 2.5)
        let handle2 = Path(roundedRect: CGRect(x: 244, y: 78, width: 20, height: 5), cornerRadius: 2.5)
        ctx.fill(handle1, with: .color(Color.black.opacity(0.30)))
        ctx.fill(handle2, with: .color(Color.black.opacity(0.30)))

        // 后视镜
        let mirror = Path(roundedRect: CGRect(x: 142, y: 66, width: 14, height: 8), cornerRadius: 3)
        ctx.fill(mirror, with: .color(paint.dark))
        ctx.stroke(mirror, with: .color(Color.black.opacity(0.25)), lineWidth: 0.8)

        // 前大灯
        let headlight = Path(roundedRect: CGRect(x: 24, y: 76, width: 30, height: 9), cornerRadius: 4)
        ctx.fill(headlight, with: .linearGradient(
            Gradient(colors: [Color(red: 0.86, green: 0.93, blue: 1.0), Color(red: 0.55, green: 0.70, blue: 0.86)]),
            startPoint: CGPoint(x: 24, y: 76),
            endPoint: CGPoint(x: 54, y: 85)
        ))
        ctx.stroke(headlight, with: .color(Color.black.opacity(0.18)), lineWidth: 0.8)

        // 尾灯
        let taillight = Path(roundedRect: CGRect(x: 310, y: 74, width: 16, height: 10), cornerRadius: 3)
        ctx.fill(taillight, with: .linearGradient(
            Gradient(colors: [Color(red: 1.0, green: 0.35, blue: 0.30), Color(red: 0.72, green: 0.10, blue: 0.10)]),
            startPoint: CGPoint(x: 310, y: 74),
            endPoint: CGPoint(x: 326, y: 84)
        ))

        // 进气格栅 / 前包围
        let grille = Path(roundedRect: CGRect(x: 16, y: 92, width: 26, height: 11), cornerRadius: 4)
        ctx.fill(grille, with: .color(Color.black.opacity(0.55)))

        // 车顶行李架
        let rail = Path { p in
            p.move(to: CGPoint(x: 150, y: 24))
            p.addLine(to: CGPoint(x: 232, y: 25))
        }
        ctx.stroke(rail, with: .color(Color.black.opacity(0.35)), style: StrokeStyle(lineWidth: 3, lineCap: .round))

        // 轮拱（深色）
        for center in [CGPoint(x: 88, y: 108), CGPoint(x: 258, y: 108)] {
            let arch = Path(ellipseIn: CGRect(x: center.x - 33, y: center.y - 33, width: 66, height: 66))
            ctx.fill(arch, with: .color(Color.black.opacity(0.38)))
        }

        // 轮胎 + 轮毂
        for center in [CGPoint(x: 88, y: 108), CGPoint(x: 258, y: 108)] {
            let tire = Path(ellipseIn: CGRect(x: center.x - 27, y: center.y - 27, width: 54, height: 54))
            ctx.fill(tire, with: .linearGradient(
                Gradient(colors: [Color(red: 0.16, green: 0.17, blue: 0.19), Color(red: 0.05, green: 0.05, blue: 0.06)]),
                startPoint: CGPoint(x: center.x, y: center.y - 27),
                endPoint: CGPoint(x: center.x, y: center.y + 27)
            ))
            let rim = Path(ellipseIn: CGRect(x: center.x - 16, y: center.y - 16, width: 32, height: 32))
            ctx.fill(rim, with: .linearGradient(
                Gradient(colors: [Color(red: 0.86, green: 0.88, blue: 0.90), Color(red: 0.45, green: 0.48, blue: 0.52)]),
                startPoint: CGPoint(x: center.x, y: center.y - 16),
                endPoint: CGPoint(x: center.x, y: center.y + 16)
            ))
            let hub = Path(ellipseIn: CGRect(x: center.x - 6, y: center.y - 6, width: 12, height: 12))
            ctx.fill(hub, with: .color(Color(red: 0.20, green: 0.22, blue: 0.25)))
        }
    }

    private func bodyPath() -> Path {
        var p = Path()
        p.move(to: CGPoint(x: 20, y: 104))
        p.addQuadCurve(to: CGPoint(x: 30, y: 80), control: CGPoint(x: 16, y: 92))       // 前保险杠
        p.addQuadCurve(to: CGPoint(x: 90, y: 68), control: CGPoint(x: 50, y: 69))        // 引擎盖
        p.addLine(to: CGPoint(x: 132, y: 34))                                            // A 柱
        p.addQuadCurve(to: CGPoint(x: 186, y: 26), control: CGPoint(x: 156, y: 26))      // 车顶前段
        p.addLine(to: CGPoint(x: 240, y: 29))                                            // 车顶后段
        p.addQuadCurve(to: CGPoint(x: 302, y: 66), control: CGPoint(x: 282, y: 38))      // D 柱 / 后窗斜面
        p.addQuadCurve(to: CGPoint(x: 326, y: 86), control: CGPoint(x: 322, y: 72))      // 尾门
        p.addLine(to: CGPoint(x: 328, y: 102))                                           // 后保险杠
        p.addQuadCurve(to: CGPoint(x: 318, y: 110), control: CGPoint(x: 328, y: 108))
        p.addLine(to: CGPoint(x: 30, y: 110))
        p.addQuadCurve(to: CGPoint(x: 20, y: 104), control: CGPoint(x: 22, y: 109))
        p.closeSubpath()
        return p
    }

    private func topHighlightPath() -> Path {
        var p = Path()
        p.move(to: CGPoint(x: 30, y: 80))
        p.addQuadCurve(to: CGPoint(x: 90, y: 68), control: CGPoint(x: 50, y: 69))
        p.addLine(to: CGPoint(x: 132, y: 34))
        p.addQuadCurve(to: CGPoint(x: 186, y: 26), control: CGPoint(x: 156, y: 26))
        p.addLine(to: CGPoint(x: 240, y: 29))
        p.addQuadCurve(to: CGPoint(x: 300, y: 64), control: CGPoint(x: 280, y: 38))
        p.addQuadCurve(to: CGPoint(x: 250, y: 56), control: CGPoint(x: 280, y: 56))
        p.addLine(to: CGPoint(x: 120, y: 52))
        p.addQuadCurve(to: CGPoint(x: 60, y: 76), control: CGPoint(x: 90, y: 66))
        p.closeSubpath()
        return p
    }

    private func glassPath() -> Path {
        var p = Path()
        // 前风挡 + 前车窗
        p.move(to: CGPoint(x: 138, y: 40))
        p.addLine(to: CGPoint(x: 180, y: 33))
        p.addLine(to: CGPoint(x: 180, y: 68))
        p.addLine(to: CGPoint(x: 108, y: 68))
        p.closeSubpath()
        // 后车窗
        p.move(to: CGPoint(x: 190, y: 33))
        p.addLine(to: CGPoint(x: 236, y: 35))
        p.addQuadCurve(to: CGPoint(x: 276, y: 68), control: CGPoint(x: 258, y: 48))
        p.addLine(to: CGPoint(x: 190, y: 68))
        p.closeSubpath()
        return p
    }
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
                // 预览
                VStack(spacing: 8) {
                    CarArtView(paint: model.paint)
                        .frame(height: 138)
                        .frame(maxWidth: .infinity)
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
