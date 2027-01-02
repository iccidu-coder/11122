import SwiftUI

// MARK: - 颜色工具

/// sRGB 浮点颜色（0...1），用于 3D 车身的程序化明暗计算。
struct RGBColor {
    var r: Double
    var g: Double
    var b: Double

    var color: Color {
        Color(.sRGB, red: r, green: g, blue: b, opacity: 1)
    }

    func scaled(_ k: Double, add: Double = 0) -> RGBColor {
        RGBColor(r: min(1, max(0, r * k + add)), g: min(1, max(0, g * k + add)), b: min(1, max(0, b * k + add)))
    }
}

private func mixRGB(_ a: RGBColor, _ c: RGBColor, _ t: Double) -> RGBColor {
    let k = max(0, min(1, t))
    return RGBColor(r: a.r + (c.r - a.r) * k, g: a.g + (c.g - a.g) * k, b: a.b + (c.b - a.b) * k)
}

// MARK: - 哈弗 H6 第三代 · 程序化 3D 车身渲染器

/// 以 Canvas 矢量面片模拟 3D 车模（无贴图、无模型文件）：
/// 以 13 个横截面放样出车身，加上前脸/尾灯/轮毂/后视镜等装饰面片与四个车轮，
/// 按偏航角（yaw）绕车身竖轴旋转、透视投影、画家算法排序、逐面光照着色。
/// 车漆颜色实时变化，黑色（曜石黑）为默认。
enum Car3D {

    // MARK: 材质

    enum Mat {
        case paint, trim, under, glass
        case grille, chrome, headlight, drl, taillight, silver
        case tire, tireFace, rim, spokeGap, hub, arch, handle, mirror
        case frontCap, rearCap
    }

    struct Face {
        var verts: [V3]
        var mat: Mat
        var axle: Double = 0
        var side: Double = 0
    }

    /// 三维点（米）：x 车长方向（车头 +x），y 高度（地面 0），z 车宽方向（右侧 +z）。
    struct V3 {
        var x: Double
        var y: Double
        var z: Double
    }

    // MARK: 常量（尺寸参考哈弗 H6 第三代：4653 × 1886 × 1730 mm，轴距 2738 mm）

    static let camDist = 9.0
    static let pitch = 9.0 * Double.pi / 180.0
    static let wheelR = 0.372
    static let wheelY = 0.372
    static let wheelZOut = 0.955
    static let wheelZIn = 0.74
    static let axleFront = 1.36
    static let axleRear = -1.37

    private static let lightDir: V3 = normalize(V3(x: -0.42, y: 0.78, z: 0.62))
    private static let halfDir: V3 = normalize(V3(x: -0.42, y: 0.78, z: 1.62))

    private static let trimRGB = RGBColor(r: 0.105, g: 0.115, b: 0.135)
    private static let glassLight = RGBColor(r: 0.27, g: 0.36, b: 0.46)
    private static let glassDark = RGBColor(r: 0.07, g: 0.10, b: 0.15)
    private static let chromeRGB = RGBColor(r: 0.62, g: 0.65, b: 0.70)
    private static let headlightRGB = RGBColor(r: 0.88, g: 0.94, b: 1.0)
    private static let drlRGB = RGBColor(r: 0.933, g: 0.965, b: 1.0)
    private static let taillightRGB = RGBColor(r: 1.0, g: 0.22, b: 0.20)
    private static let silverRGB = RGBColor(r: 0.74, g: 0.77, b: 0.81)
    private static let tireRGB = RGBColor(r: 0.065, g: 0.065, b: 0.075)
    private static let grilleRGB = RGBColor(r: 0.086, g: 0.094, b: 0.11)
    private static let spokeGapRGB = RGBColor(r: 0.157, g: 0.169, b: 0.188)
    private static let hubRGB = RGBColor(r: 0.22, g: 0.232, b: 0.255)

    // MARK: 向量工具

    private static func normalize(_ v: V3) -> V3 {
        let len = (v.x * v.x + v.y * v.y + v.z * v.z).squareRoot()
        if len < 1e-9 { return V3(x: 0, y: 0, z: 1) }
        return V3(x: v.x / len, y: v.y / len, z: v.z / len)
    }

    private static func dot(_ a: V3, _ b: V3) -> Double {
        a.x * b.x + a.y * b.y + a.z * b.z
    }

    private static func cross(_ a: V3, _ b: V3) -> V3 {
        V3(x: a.y * b.z - a.z * b.y, y: a.z * b.x - a.x * b.z, z: a.x * b.y - a.y * b.x)
    }

    private static func centroid(_ verts: [V3]) -> V3 {
        var x = 0.0, y = 0.0, z = 0.0
        for v in verts {
            x += v.x
            y += v.y
            z += v.z
        }
        let n = Double(max(1, verts.count))
        return V3(x: x / n, y: y / n, z: z / n)
    }

    private static func faceNormal(_ verts: [V3]) -> V3 {
        guard verts.count >= 3 else { return V3(x: 0, y: 0, z: 1) }
        let u = V3(x: verts[1].x - verts[0].x, y: verts[1].y - verts[0].y, z: verts[1].z - verts[0].z)
        let v = V3(x: verts[2].x - verts[0].x, y: verts[2].y - verts[0].y, z: verts[2].z - verts[0].z)
        return normalize(cross(u, v))
    }

    // MARK: 车身放样截面

    /// 截面参数：(x 位置, 车身半宽, 车顶半宽, 底边高, 腰线高, 车顶高)
    private struct RingSpec {
        var x: Double
        var wb: Double
        var wr: Double
        var bottom: Double
        var belt: Double
        var roof: Double
    }

    private static let ringSpecs: [RingSpec] = [
        RingSpec(x: -2.3265, wb: 0.800, wr: 0.720, bottom: 0.36, belt: 0.990, roof: 1.060),  // 0 尾部端面
        RingSpec(x: -2.2950, wb: 0.910, wr: 0.800, bottom: 0.32, belt: 1.060, roof: 1.120),  // 1 尾门
        RingSpec(x: -2.1000, wb: 0.940, wr: 0.800, bottom: 0.22, belt: 1.140, roof: 1.390),  // 2 后风挡下沿
        RingSpec(x: -1.7000, wb: 0.943, wr: 0.720, bottom: 0.19, belt: 1.140, roof: 1.575),  // 3 车顶后沿（尾翼）
        RingSpec(x: -1.2500, wb: 0.943, wr: 0.735, bottom: 0.19, belt: 1.115, roof: 1.635),  // 4 车顶后中
        RingSpec(x: -0.5500, wb: 0.943, wr: 0.745, bottom: 0.19, belt: 1.080, roof: 1.665),  // 5 车顶中
        RingSpec(x: 0.0400, wb: 0.943, wr: 0.745, bottom: 0.19, belt: 1.045, roof: 1.660),   // 6 B 柱后
        RingSpec(x: 0.1600, wb: 0.943, wr: 0.740, bottom: 0.19, belt: 1.035, roof: 1.650),   // 7 B 柱前
        RingSpec(x: 0.7000, wb: 0.943, wr: 0.720, bottom: 0.19, belt: 1.010, roof: 1.570),   // 8 前风挡上沿
        RingSpec(x: 1.3400, wb: 0.943, wr: 0.860, bottom: 0.19, belt: 0.990, roof: 1.090),   // 9 前风挡下沿
        RingSpec(x: 1.9500, wb: 0.935, wr: 0.835, bottom: 0.21, belt: 0.950, roof: 0.990),   // 10 引擎盖前
        RingSpec(x: 2.2000, wb: 0.905, wr: 0.810, bottom: 0.30, belt: 0.860, roof: 0.905),   // 11 车头
        RingSpec(x: 2.3265, wb: 0.790, wr: 0.720, bottom: 0.37, belt: 0.790, roof: 0.850),   // 12 前脸端面
    ]

    private static func ringPoints(_ r: RingSpec) -> [V3] {
        let x = r.x
        let low = r.bottom + 0.34 * (r.belt - r.bottom)
        return [
            V3(x: x, y: r.bottom, z: 0),
            V3(x: x, y: r.bottom, z: r.wb * 0.90),
            V3(x: x, y: low, z: r.wb * 0.995),
            V3(x: x, y: r.belt, z: r.wb * 0.975),
            V3(x: x, y: r.roof, z: r.wr),
            V3(x: x, y: r.roof, z: 0),
            V3(x: x, y: r.roof, z: -r.wr),
            V3(x: x, y: r.belt, z: -r.wb * 0.975),
            V3(x: x, y: low, z: -r.wb * 0.995),
            V3(x: x, y: r.bottom, z: -r.wb * 0.90),
        ]
    }

    // MARK: 几何构建（只做一次）

    private static func buildBody() -> [Face] {
        var out: [Face] = []
        let rings = ringSpecs.map { ringPoints($0) }
        // 侧窗区间（截面 j -> j+1）：3/4/5 后侧窗、6 B 柱（黑饰板）、7 前门窗
        let sideGlass: [Int: Mat] = [3: .glass, 4: .glass, 5: .glass, 6: .trim, 7: .glass]
        // 顶面玻璃区间：2 后风挡、8 前风挡
        let topGlass: [Int: Mat] = [2: .glass, 8: .glass]

        if rings.count >= 2 {
            for j in 0..<(rings.count - 1) {
                let a = rings[j]
                let b = rings[j + 1]
                for i in 0..<10 {
                    let k = (i + 1) % 10
                    let verts = [a[i], a[k], b[k], b[i]]
                    let mat: Mat
                    switch i {
                    case 0, 9: mat = .under
                    case 1, 8: mat = .trim
                    case 2, 7: mat = .paint
                    case 3, 6: mat = sideGlass[j] ?? .paint
                    case 4, 5: mat = topGlass[j] ?? .paint
                    default: mat = .paint
                    }
                    out.append(Face(verts: verts, mat: mat))
                }
            }
        }
        if let first = rings.first { out.append(Face(verts: first, mat: .rearCap)) }
        if let last = rings.last { out.append(Face(verts: last, mat: .frontCap)) }
        return out
    }

    private static func boxFaces(x0: Double, x1: Double, y0: Double, y1: Double, z0: Double, z1: Double, mat: Mat) -> [Face] {
        let za = min(z0, z1)
        let zb = max(z0, z1)
        let p: [V3] = [
            V3(x: x0, y: y0, z: za), V3(x: x1, y: y0, z: za), V3(x: x1, y: y1, z: za), V3(x: x0, y: y1, z: za),
            V3(x: x0, y: y0, z: zb), V3(x: x1, y: y0, z: zb), V3(x: x1, y: y1, z: zb), V3(x: x0, y: y1, z: zb),
        ]
        let idx: [(Int, Int, Int, Int)] = [(0, 1, 2, 3), (5, 4, 7, 6), (4, 0, 3, 7), (1, 5, 6, 2), (3, 2, 6, 7), (4, 5, 1, 0)]
        return idx.map { Face(verts: [p[$0.0], p[$0.1], p[$0.2], p[$0.3]], mat: mat) }
    }

    private static func buildDecor() -> [Face] {
        var out: [Face] = []
        let fx = 2.341

        // 前格栅（六边形大嘴的简化梯形）
        out.append(Face(verts: [
            V3(x: fx, y: 0.435, z: -0.575), V3(x: fx, y: 0.435, z: 0.575),
            V3(x: fx, y: 0.80, z: 0.515), V3(x: fx, y: 0.80, z: -0.515),
        ], mat: .grille))
        // 镀铬横条
        for y in [0.50, 0.585, 0.67] {
            let half = 0.44 + (y - 0.50) * 0.12
            out.append(Face(verts: [
                V3(x: fx + 0.004, y: y, z: -half), V3(x: fx + 0.004, y: y, z: half),
                V3(x: fx + 0.004, y: y + 0.028, z: half), V3(x: fx + 0.004, y: y + 0.028, z: -half),
            ], mat: .chrome))
        }
        // 下进气口
        out.append(Face(verts: [
            V3(x: fx + 0.002, y: 0.375, z: -0.63), V3(x: fx + 0.002, y: 0.375, z: 0.63),
            V3(x: fx + 0.002, y: 0.435, z: 0.585), V3(x: fx + 0.002, y: 0.435, z: -0.585),
        ], mat: .trim))

        // 前大灯（细长 LED）+ 日行灯 + 贯穿镀铬饰条
        for s in [1.0, -1.0] {
            let z0 = 0.34 * s
            let z1 = 0.76 * s
            out.append(Face(verts: [
                V3(x: 2.302, y: 0.795, z: z0), V3(x: 2.302, y: 0.795, z: z1),
                V3(x: 2.288, y: 0.852, z: z1 * 0.94), V3(x: 2.288, y: 0.852, z: z0),
            ], mat: .headlight))
            out.append(Face(verts: [
                V3(x: 2.300, y: 0.812, z: 0.40 * s), V3(x: 2.300, y: 0.812, z: 0.72 * s),
                V3(x: 2.299, y: 0.822, z: 0.70 * s), V3(x: 2.299, y: 0.822, z: 0.40 * s),
            ], mat: .drl))
        }
        out.append(Face(verts: [
            V3(x: 2.322, y: 0.800, z: -0.76), V3(x: 2.322, y: 0.800, z: 0.76),
            V3(x: 2.320, y: 0.814, z: 0.76), V3(x: 2.320, y: 0.814, z: -0.76),
        ], mat: .chrome))

        // 贯穿式尾灯
        let rx = -2.340
        out.append(Face(verts: [
            V3(x: rx, y: 0.905, z: -0.70), V3(x: rx, y: 0.905, z: 0.70),
            V3(x: rx, y: 0.975, z: 0.68), V3(x: rx, y: 0.975, z: -0.68),
        ], mat: .taillight))
        // 后保险杠下护板 + 银色饰条
        out.append(Face(verts: [
            V3(x: rx + 0.002, y: 0.355, z: -0.74), V3(x: rx + 0.002, y: 0.355, z: 0.74),
            V3(x: rx + 0.002, y: 0.50, z: 0.68), V3(x: rx + 0.002, y: 0.50, z: -0.68),
        ], mat: .trim))
        out.append(Face(verts: [
            V3(x: rx - 0.002, y: 0.42, z: -0.47), V3(x: rx - 0.002, y: 0.42, z: 0.47),
            V3(x: rx - 0.002, y: 0.458, z: 0.44), V3(x: rx - 0.002, y: 0.458, z: -0.44),
        ], mat: .silver))

        // 后视镜
        for s in [1.0, -1.0] {
            out.append(contentsOf: boxFaces(x0: 0.87, x1: 1.05, y0: 1.03, y1: 1.12, z0: 0.95 * s, z1: 1.09 * s, mat: .mirror))
        }
        // 门把手
        for s in [1.0, -1.0] {
            for hx in [0.30, -0.52] {
                out.append(Face(verts: [
                    V3(x: hx - 0.085, y: 0.955, z: 0.944 * s), V3(x: hx + 0.085, y: 0.955, z: 0.944 * s),
                    V3(x: hx + 0.085, y: 0.985, z: 0.944 * s), V3(x: hx - 0.085, y: 0.985, z: 0.944 * s),
                ], mat: .handle))
            }
        }
        // 车顶扰流板
        out.append(contentsOf: boxFaces(x0: -1.88, x1: -1.70, y0: 1.585, y1: 1.625, z0: -0.68, z1: 0.68, mat: .paint))
        return out
    }

    private static func buildWheels() -> [Face] {
        var out: [Face] = []
        let seg = 26
        let rimR = 0.250
        let hubR = 0.078
        for side in [1.0, -1.0] {
            for axle in [axleFront, axleRear] {
                let zo = wheelZOut * side
                let zi = wheelZIn * side
                var outer: [V3] = []
                var inner: [V3] = []
                for i in 0..<seg {
                    let a = 2.0 * Double.pi * Double(i) / Double(seg)
                    let px = axle + wheelR * cos(a)
                    let py = wheelY + wheelR * sin(a)
                    outer.append(V3(x: px, y: py, z: zo))
                    inner.append(V3(x: px, y: py, z: zi))
                }
                out.append(Face(verts: outer, mat: .tireFace, axle: axle, side: side))
                for i in 0..<seg {
                    let k = (i + 1) % seg
                    out.append(Face(verts: [outer[i], outer[k], inner[k], inner[i]], mat: .tire, axle: axle, side: side))
                }
                // 轮辋（银色圆盘），略微外移使其在深度排序中压过轮胎面
                let zr = zo + 0.006 * side
                var rim: [V3] = []
                for i in 0..<seg {
                    let a = 2.0 * Double.pi * Double(i) / Double(seg)
                    rim.append(V3(x: axle + rimR * cos(a), y: wheelY + rimR * sin(a), z: zr))
                }
                out.append(Face(verts: rim, mat: .rim, axle: axle, side: side))
                // 5 个辐条间隙（深色楔形）
                for k in 0..<5 {
                    let a0 = 2.0 * Double.pi * Double(k) / 5.0 + 0.30
                    let a1 = a0 + 0.36
                    let zg = zr + 0.004 * side
                    let p0 = V3(x: axle + hubR * cos(a0), y: wheelY + hubR * sin(a0), z: zg)
                    let p1 = V3(x: axle + hubR * cos(a1), y: wheelY + hubR * sin(a1), z: zg)
                    let p2 = V3(x: axle + (rimR - 0.04) * cos(a1), y: wheelY + (rimR - 0.04) * sin(a1), z: zg)
                    let p3 = V3(x: axle + (rimR - 0.04) * cos(a0), y: wheelY + (rimR - 0.04) * sin(a0), z: zg)
                    out.append(Face(verts: [p0, p1, p2, p3], mat: .spokeGap, axle: axle, side: side))
                }
                // 中心盖
                var hub: [V3] = []
                let zh = zr + 0.008 * side
                for i in 0..<16 {
                    let a = 2.0 * Double.pi * Double(i) / 16.0
                    hub.append(V3(x: axle + hubR * cos(a), y: wheelY + hubR * sin(a), z: zh))
                }
                out.append(Face(verts: hub, mat: .hub, axle: axle, side: side))
            }
        }
        return out
    }

    /// 轮拱黑色包边（上半圈弧形带，单块多边形避免拼接缝）。
    private static func buildArches() -> [Face] {
        var out: [Face] = []
        let steps = 20
        let za = wheelZOut + 0.004
        for side in [1.0, -1.0] {
            for axle in [axleFront, axleRear] {
                var verts: [V3] = []
                var outerArc: [V3] = []
                var innerArc: [V3] = []
                for i in 0...steps {
                    let deg = -6.0 + 192.0 * Double(i) / Double(steps)
                    let a = deg * Double.pi / 180.0
                    innerArc.append(V3(x: axle + wheelR * cos(a), y: wheelY + wheelR * sin(a), z: za * side))
                    outerArc.append(V3(x: axle + (wheelR + 0.05) * cos(a), y: wheelY + (wheelR + 0.05) * sin(a), z: za * side))
                }
                verts.append(contentsOf: outerArc)
                verts.append(contentsOf: innerArc.reversed())
                out.append(Face(verts: verts, mat: .arch, axle: axle, side: side))
            }
        }
        return out
    }

    private static let loftFaces: [Face] = buildBody()
    private static let decorFaces: [Face] = buildDecor()
    private static let bodyFaces: [Face] = loftFaces + decorFaces
    private static let wheelFaces: [Face] = buildWheels()
    private static let archFaces: [Face] = buildArches()

    // MARK: 着色

    private static func shade(_ mat: Mat, _ b: Double, _ spec: Double, _ paint: CarPaint) -> RGBColor {
        let p = paint.rgb
        switch mat {
        case .paint, .frontCap, .rearCap, .mirror:
            let base: RGBColor
            if b < 0.52 {
                base = mixRGB(p.dark, p.base, b / 0.52)
            } else {
                base = mixRGB(p.base, p.light, (b - 0.52) / 0.48 * 0.85)
            }
            return base.scaled(1.0, add: spec * 0.38)
        case .trim:
            return trimRGB.scaled(0.58 + 0.55 * b, add: spec * 0.06)
        case .under:
            return trimRGB.scaled(0.25 + 0.20 * b)
        case .arch:
            return trimRGB.scaled(0.50 + 0.45 * b, add: spec * 0.05)
        case .glass:
            let base = mixRGB(glassDark, glassLight, b * 0.95)
            return base.scaled(1.0, add: spec * 0.55)
        case .grille:
            return grilleRGB
        case .chrome:
            return chromeRGB.scaled(0.55 + 0.55 * b)
        case .headlight:
            return headlightRGB
        case .drl:
            return drlRGB
        case .taillight:
            return taillightRGB.scaled(0.82 + 0.25 * b)
        case .silver:
            return silverRGB.scaled(0.55 + 0.50 * b, add: spec * 0.35)
        case .tire, .tireFace:
            return tireRGB.scaled(0.80 + 0.55 * b)
        case .rim:
            return silverRGB.scaled(0.60 + 0.55 * b, add: spec * 0.45)
        case .spokeGap:
            return spokeGapRGB
        case .hub:
            return hubRGB
        case .handle:
            return chromeRGB.scaled(0.55 + 0.35 * b)
        }
    }

    // MARK: 投影

    /// 相机投影：先绕竖轴旋转 yaw，再按俯仰角 pitch 做斜视，最后透视投影。
    private struct Projector {
        let cosY: Double
        let sinY: Double
        let cosP: Double
        let sinP: Double
        let scale: Double
        let centerX: Double
        let centerY: Double

        init(size: CGSize, yawDegrees: Double) {
            let yaw = yawDegrees * Double.pi / 180.0
            self.cosY = cos(yaw)
            self.sinY = sin(yaw)
            self.cosP = cos(Car3D.pitch)
            self.sinP = sin(Car3D.pitch)
            let w = Double(size.width)
            let h = Double(size.height)
            // 车体在归一化投影下最大宽约 0.575、高约 0.225，预留阴影空间
            let s = min(w * 0.92 / 0.575, h * 0.80 / 0.225)
            self.scale = s
            self.centerX = w / 2.0
            self.centerY = h / 2.0 + 0.08 * s - 0.02 * h
        }

        func project(_ p: Car3D.V3) -> (point: CGPoint, depth: Double) {
            let x1 = p.x * cosY - p.z * sinY
            let z1 = p.x * sinY + p.z * cosY
            let yy = p.y * cosP - z1 * sinP
            let cz = p.y * sinP + z1 * cosP
            let den = Car3D.camDist - cz
            let sx = x1 / den * scale + centerX
            let sy = -yy / den * scale + centerY
            return (CGPoint(x: sx, y: sy), cz)
        }

        /// 把世界空间法线旋转到相机空间（只旋转，不平移）。
        func rotateNormal(_ n: Car3D.V3) -> Car3D.V3 {
            let x1 = n.x * cosY - n.z * sinY
            let z1 = n.x * sinY + n.z * cosY
            let yy = n.y * cosP - z1 * sinP
            let cz = n.y * sinP + z1 * cosP
            return Car3D.V3(x: x1, y: yy, z: cz)
        }
    }

    private struct DrawItem {
        var depth: Double
        var path: Path
        var color: Color
    }

    private static func makePath(_ verts: [V3], projector proj: Projector) -> (Path, Double) {
        var path = Path()
        var depth = 0.0
        for (i, v) in verts.enumerated() {
            let (pt, d) = proj.project(v)
            if i == 0 {
                path.move(to: pt)
            } else {
                path.addLine(to: pt)
            }
            depth += d
        }
        path.closeSubpath()
        depth /= Double(max(1, verts.count))
        return (path, depth)
    }

    private static func lightValues(normal: V3, projector proj: Projector) -> (brightness: Double, spec: Double)? {
        let cn = proj.rotateNormal(normalize(normal))
        guard cn.z > 0.0001 else { return nil }
        let diff = max(0.0, dot(cn, lightDir))
        let spec = pow(max(0.0, dot(cn, halfDir)), 26.0)
        let b = max(0.0, min(1.0, 0.30 + 0.74 * diff))
        return (b, spec)
    }

    /// 车身 / 装饰面片的朝外法线（与原型脚本一致）。
    private static func outwardNormal(for face: Face) -> V3 {
        var n = faceNormal(face.verts)
        let cen = centroid(face.verts)
        switch face.mat {
        case .frontCap, .grille, .chrome, .headlight, .drl:
            n = V3(x: 1, y: 0, z: 0)
        case .rearCap, .taillight:
            n = V3(x: -1, y: 0, z: 0)
        case .mirror:
            let mz: Double = cen.z > 0 ? 1.02 : -1.02
            let d = V3(x: cen.x - 0.96, y: cen.y - 1.075, z: cen.z - mz)
            if dot(n, d) < 0 { n = V3(x: -n.x, y: -n.y, z: -n.z) }
        case .handle:
            let hz: Double = (face.verts.first?.z ?? 0)
            n = V3(x: 0, y: 0, z: hz > 0 ? 1 : -1)
        default:
            // 前后保险杠上的装饰面片：强制朝车头 / 车尾
            if abs(cen.x) > 2.33 && (face.mat == .trim || face.mat == .silver) {
                n = V3(x: cen.x > 0 ? 1 : -1, y: 0, z: 0)
            } else {
                let d = V3(x: 0, y: cen.y - 0.87, z: cen.z)
                if dot(n, d) < 0 { n = V3(x: -n.x, y: -n.y, z: -n.z) }
            }
        }
        return n
    }

    private static func makeBodyItem(_ face: Face, projector proj: Projector, paint: CarPaint) -> DrawItem? {
        let n = outwardNormal(for: face)
        guard let lit = lightValues(normal: n, projector: proj) else { return nil }
        let (path, depth) = makePath(face.verts, projector: proj)
        let col = shade(face.mat, lit.brightness, lit.spec, paint)
        return DrawItem(depth: depth, path: path, color: col.color)
    }

    private static func makeWheelItem(_ face: Face, projector proj: Projector, paint: CarPaint) -> DrawItem? {
        let cen = centroid(face.verts)
        let normal: V3
        switch face.mat {
        case .tire:
            normal = normalize(V3(x: cen.x - face.axle, y: cen.y - wheelY, z: 0))
        case .tireFace, .rim, .spokeGap, .hub, .arch:
            normal = V3(x: 0, y: 0, z: face.side)
        default:
            normal = V3(x: 0, y: 0, z: face.side)
        }
        guard let lit = lightValues(normal: normal, projector: proj) else { return nil }
        let (path, depth) = makePath(face.verts, projector: proj)
        let col = shade(face.mat, lit.brightness, lit.spec, paint)
        return DrawItem(depth: depth, path: path, color: col.color)
    }

    // MARK: 主入口

    /// 在 Canvas 中绘制 3D 车模。
    /// - Parameters:
    ///   - yawDegrees: 绕车身竖轴的旋转角（度）。0 = 正侧面（车头朝右），约 26° = 前 3/4 视角；可无限旋转。
    static func draw(in ctx: inout GraphicsContext, size: CGSize, paint: CarPaint, yawDegrees: Double) {
        guard size.width > 4, size.height > 4 else { return }
        let proj = Projector(size: size, yawDegrees: yawDegrees)

        // 地面阴影（投影椭圆 + 模糊）
        var shadow = Path()
        let shadowSeg = 40
        for i in 0...shadowSeg {
            let a = 2.0 * Double.pi * Double(i) / Double(shadowSeg)
            let p = V3(x: 2.42 * cos(a), y: 0.004, z: 1.14 * sin(a))
            let (pt, _) = proj.project(p)
            if i == 0 { shadow.move(to: pt) } else { shadow.addLine(to: pt) }
        }
        shadow.closeSubpath()
        let blurRadius = max(5.0, Double(size.width) / 55.0)
        ctx.drawLayer { layer in
            layer.addFilter(.blur(radius: CGFloat(blurRadius)))
            layer.fill(shadow, with: .color(Color.black.opacity(0.26)))
        }

        func sideTowardCamera(_ side: Double) -> Bool {
            proj.rotateNormal(V3(x: 0, y: 0, z: side)).z > 0
        }

        // 1) 远侧车轮先画
        for side in [1.0, -1.0] where !sideTowardCamera(side) {
            var items: [DrawItem] = []
            for f in wheelFaces where f.side == side {
                if let it = makeWheelItem(f, projector: proj, paint: paint) { items.append(it) }
            }
            items.sort { $0.depth < $1.depth }
            for it in items {
                ctx.fill(it.path, with: .color(it.color))
            }
        }

        // 2) 车身 + 装饰面片，按深度由远到近绘制
        var bodyItems: [DrawItem] = []
        bodyItems.reserveCapacity(bodyFaces.count)
        for f in bodyFaces {
            if let it = makeBodyItem(f, projector: proj, paint: paint) { bodyItems.append(it) }
        }
        bodyItems.sort { $0.depth < $1.depth }
        for it in bodyItems {
            ctx.fill(it.path, with: .color(it.color))
        }

        // 3) 近侧车轮 + 轮拱包边
        for side in [1.0, -1.0] where sideTowardCamera(side) {
            var items: [DrawItem] = []
            for f in wheelFaces where f.side == side {
                if let it = makeWheelItem(f, projector: proj, paint: paint) { items.append(it) }
            }
            items.sort { $0.depth < $1.depth }
            for it in items {
                ctx.fill(it.path, with: .color(it.color))
            }
            for f in archFaces where f.side == side {
                if let it = makeWheelItem(f, projector: proj, paint: paint) {
                    ctx.fill(it.path, with: .color(it.color))
                }
            }
        }
    }
}

// MARK: - 可滑动的 3D 车辆展示（左右拖动旋转 + 惯性）

struct CarShowcaseView: View {
    var paint: CarPaint = .obsidian
    var initialYaw: Double = 26
    var onTap: (() -> Void)? = nil

    @State private var yaw: Double = 26
    @State private var ready = false
    @State private var isDragging = false
    @State private var lastTranslation: CGFloat = 0
    @State private var velocity: Double = 0
    @State private var inertiaTask: Task<Void, Never>?

    var body: some View {
        Canvas { context, size in
            Car3D.draw(in: &context, size: size, paint: paint, yawDegrees: yaw)
        }
        .contentShape(Rectangle())
        .gesture(dragGesture)
        .onTapGesture {
            if let onTap { onTap() }
        }
        .onAppear {
            if !ready {
                yaw = initialYaw
                ready = true
            }
        }
        .onDisappear {
            inertiaTask?.cancel()
            inertiaTask = nil
        }
    }

    private var dragGesture: some Gesture {
        DragGesture(minimumDistance: 8)
            .onChanged { value in
                if !isDragging {
                    // 优先响应横向滑动，避免与页面纵向滚动抢手势
                    guard abs(value.translation.width) >= abs(value.translation.height) else { return }
                    isDragging = true
                    lastTranslation = 0
                    velocity = 0
                    inertiaTask?.cancel()
                    inertiaTask = nil
                }
                let dx = value.translation.width - lastTranslation
                lastTranslation = value.translation.width
                let delta = -Double(dx) * 0.5
                yaw += delta
                velocity = velocity * 0.55 + delta * 0.45
            }
            .onEnded { value in
                guard isDragging else { return }
                isDragging = false
                lastTranslation = 0
                let predicted = -Double(value.predictedEndTranslation.width - value.translation.width) * 0.5
                var v = abs(predicted) > abs(velocity) ? predicted : velocity
                v = max(-20, min(20, v))
                startInertia(v)
            }
    }

    private func startInertia(_ startVelocity: Double) {
        guard abs(startVelocity) > 0.8 else { return }
        inertiaTask?.cancel()
        inertiaTask = Task { @MainActor in
            var v = startVelocity
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 16_000_000)
                v *= 0.92
                yaw += v
                if abs(v) < 0.2 { break }
            }
        }
    }
}
