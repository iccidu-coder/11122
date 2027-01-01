import SwiftUI

/// 全部远控分组。按车辆平台动态展示可用指令。
struct ControlSections: View {
    @EnvironmentObject var model: AppModel
    let onRequest: (CommandSpec) -> Void

    var body: some View {
        let plat = model.platform
        VStack(spacing: 14) {
            SectionHeader(title: "远程控制", systemImage: "dot.radiowaves.left.and.right", trailing: plat.displayName)

            if plat.usesBeanTech {
                acCard
                comfortCard
            } else if plat.mapsACToEngine {
                acToEngineCard
                platformHint("当前为 \(plat.displayName) 平台：仅支持锁车、解锁、关车窗/天窗、鸣笛、闪灯、远程启动/熄火；除霜、方向盘与座椅加热等舒适功能仅 BeanTech 平台可用。")
            } else {
                platformHint("当前平台（\(plat.displayName)）走通用指令通道：支持锁车、解锁、关车窗/天窗、鸣笛、闪灯、远程启动/熄火；独立空调与舒适类功能仅 BeanTech 平台支持，若下方按钮报“暂不支持”属正常现象。")
            }

            findCard
            windowCard
            engineCard
        }
    }

    // MARK: - 远程空调（BeanTech 独立指令）

    private var acCard: some View {
        ControlCard(title: "远程空调（15 分钟）", systemImage: "snowflake") {
            VStack(spacing: 12) {
                HStack {
                    Button {
                        model.setACTemp(model.acTemp - 1)
                    } label: {
                        Image(systemName: "minus.circle.fill")
                    }
                    Spacer()
                    VStack(spacing: 2) {
                        Text("\(model.acTemp)℃")
                            .font(.system(size: 34, weight: .bold, design: .rounded))
                            .foregroundStyle(Theme.cyan)
                            .monospacedDigit()
                        Text("目标温度 17~31℃")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Button {
                        model.setACTemp(model.acTemp + 1)
                    } label: {
                        Image(systemName: "plus.circle.fill")
                    }
                }
                .font(.title2)
                .foregroundStyle(Theme.blue)

                Slider(
                    value: Binding(
                        get: { Double(model.acTemp) },
                        set: { model.setACTemp(Int($0.rounded())) }
                    ),
                    in: 17...31,
                    step: 1
                )
                .tint(Theme.cyan)

                if let current = model.status?.cabinTemp {
                    HStack(spacing: 6) {
                        Image(systemName: "thermometer.medium")
                            .font(.caption)
                        Text(String(format: "当前车厢温度 %.0f℃；开启后自动允许启动发动机进行预热 / 预冷。", current))
                            .font(.caption)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                }

                HStack(spacing: 10) {
                    ActionButton(title: "开启空调", systemImage: "snowflake", tint: Theme.cyan, filled: true, disabled: model.isSending) {
                        onRequest(CarCommands.acStart(temp: model.acTemp))
                    }
                    ActionButton(title: "关闭空调", systemImage: "xmark", tint: .gray, filled: false, disabled: model.isSending) {
                        onRequest(CarCommands.acStop())
                    }
                }
            }
        }
    }

    // MARK: - 远程空调（gtsp：映射为远程启动/熄火）

    private var acToEngineCard: some View {
        ControlCard(title: "远程空调（映射为远程启动）", systemImage: "snowflake") {
            VStack(alignment: .leading, spacing: 10) {
                Text("此平台没有独立空调指令：开启空调＝远程启动发动机（15 分钟），车辆按车内上次空调设定出风；温度无法远程下发。")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                HStack(spacing: 10) {
                    ActionButton(title: "开启（远程启动）", systemImage: "snowflake", tint: .cyan, filled: true, disabled: model.isSending) {
                        onRequest(CarCommands.engineStart())
                    }
                    ActionButton(title: "关闭（远程熄火）", systemImage: "xmark", tint: .gray, filled: false, disabled: model.isSending) {
                        onRequest(CarCommands.engineStop())
                    }
                }
            }
        }
    }

    // MARK: - 找车

    private var findCard: some View {
        ControlCard(title: "寻车", systemImage: "megaphone.fill") {
            HStack(spacing: 10) {
                ActionButton(title: "鸣笛", systemImage: "speaker.wave.3.fill", tint: .blue, disabled: model.isSending) {
                    onRequest(CarCommands.whistle())
                }
                ActionButton(title: "闪灯", systemImage: "lightbulb.fill", tint: .yellow, disabled: model.isSending) {
                    onRequest(CarCommands.flash())
                }
                ActionButton(title: "鸣笛+闪灯", systemImage: "bell.fill", tint: .purple, disabled: model.isSending) {
                    onRequest(CarCommands.whistleFlash())
                }
            }
        }
    }

    // MARK: - 车窗 / 天窗

    private var windowCard: some View {
        ControlCard(title: "车窗 / 天窗", systemImage: "wind") {
            HStack(spacing: 10) {
                ActionButton(title: "关闭全车窗", systemImage: "arrow.down.to.line", tint: .blue, disabled: model.isSending) {
                    onRequest(CarCommands.windowClose())
                }
                ActionButton(title: "关闭天窗", systemImage: "arrow.down.to.line", tint: .teal, disabled: model.isSending) {
                    onRequest(CarCommands.sunroofClose())
                }
            }
        }
    }

    // MARK: - 发动机

    private var engineCard: some View {
        ControlCard(title: "远程发动机（15 分钟）", systemImage: "power") {
            HStack(spacing: 10) {
                ActionButton(title: "远程启动", systemImage: "power", tint: .green, filled: false, disabled: model.isSending) {
                    onRequest(CarCommands.engineStart())
                }
                ActionButton(title: "远程熄火", systemImage: "stop.fill", tint: .red, disabled: model.isSending) {
                    onRequest(CarCommands.engineStop())
                }
            }
        }
    }

    // MARK: - 冬季 / 舒适包（仅 BeanTech）

    private var comfortCard: some View {
        ControlCard(title: "冬季 / 舒适包", systemImage: "flame.fill") {
            VStack(spacing: 10) {
                HStack(spacing: 10) {
                    ActionButton(title: "前除霜开（15 分钟）", systemImage: "snowflake", tint: .cyan, disabled: model.isSending) {
                        onRequest(CarCommands.defrostFront(true))
                    }
                    ActionButton(title: "前除霜关", systemImage: "xmark", tint: .gray, disabled: model.isSending) {
                        onRequest(CarCommands.defrostFront(false))
                    }
                }
                HStack(spacing: 10) {
                    ActionButton(title: "后除霜开（15 分钟）", systemImage: "snowflake", tint: .cyan, disabled: model.isSending) {
                        onRequest(CarCommands.defrostBack(true))
                    }
                    ActionButton(title: "后除霜关", systemImage: "xmark", tint: .gray, disabled: model.isSending) {
                        onRequest(CarCommands.defrostBack(false))
                    }
                }
                HStack(spacing: 10) {
                    ActionButton(title: "方向盘加热开", systemImage: "thermometer.sun", tint: .orange, disabled: model.isSending) {
                        onRequest(CarCommands.steerWheelHeat(true))
                    }
                    ActionButton(title: "方向盘加热关", systemImage: "xmark", tint: .gray, disabled: model.isSending) {
                        onRequest(CarCommands.steerWheelHeat(false))
                    }
                }
                HStack(spacing: 10) {
                    ActionButton(title: "主驾座椅加热开", systemImage: "flame.fill", tint: .orange, disabled: model.isSending) {
                        onRequest(CarCommands.seatHeat(front: true, on: true))
                    }
                    ActionButton(title: "主驾座椅加热关", systemImage: "xmark", tint: .gray, disabled: model.isSending) {
                        onRequest(CarCommands.seatHeat(front: true, on: false))
                    }
                }
                HStack(spacing: 10) {
                    ActionButton(title: "副驾座椅加热开", systemImage: "flame.fill", tint: .orange, disabled: model.isSending) {
                        onRequest(CarCommands.seatHeat(front: false, on: true))
                    }
                    ActionButton(title: "副驾座椅加热关", systemImage: "xmark", tint: .gray, disabled: model.isSending) {
                        onRequest(CarCommands.seatHeat(front: false, on: false))
                    }
                }
                HStack(spacing: 10) {
                    ActionButton(title: "主驾座椅通风开", systemImage: "wind", tint: .teal, disabled: model.isSending) {
                        onRequest(CarCommands.seatVent(front: true, on: true))
                    }
                    ActionButton(title: "主驾座椅通风关", systemImage: "xmark", tint: .gray, disabled: model.isSending) {
                        onRequest(CarCommands.seatVent(front: true, on: false))
                    }
                }
                HStack(spacing: 10) {
                    ActionButton(title: "副驾座椅通风开", systemImage: "wind", tint: .teal, disabled: model.isSending) {
                        onRequest(CarCommands.seatVent(front: false, on: true))
                    }
                    ActionButton(title: "副驾座椅通风关", systemImage: "xmark", tint: .gray, disabled: model.isSending) {
                        onRequest(CarCommands.seatVent(front: false, on: false))
                    }
                }
            }
        }
    }

    private func platformHint(_ text: String) -> some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: "info.circle")
            Text(text)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .font(.caption)
        .foregroundStyle(.secondary)
        .padding(12)
        .background(Color(uiColor: .secondarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
    }
}
