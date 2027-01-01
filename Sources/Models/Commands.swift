import Foundation

/// 一条远控指令的描述：controlType + 可选 cmdBody（有序键值对）+ UI 文案。
struct CommandSpec: Identifiable {
    let id = UUID()
    let controlType: String
    let title: String
    let cmdBody: [(String, JValue)]?
    let confirmMessage: String?
}

/// 远控指令工厂（参数结构来自 gwm_cn_ha 的 button.py / climate.py / lock.py，均已实测）。
enum CarCommands {
    /// 远程启动 / 除霜默认 15 分钟，座椅 / 方向盘加热默认 10 分钟（官方 APP 默认值）
    static let engineDefrostSeconds = 900
    static let comfortSeconds = 600

    // MARK: 门锁
    static func lock() -> CommandSpec {
        CommandSpec(controlType: "VEHICLE_LOCK", title: "锁车", cmdBody: nil, confirmMessage: nil)
    }

    static func unlock() -> CommandSpec {
        CommandSpec(controlType: "VEHICLE_UNLOCK", title: "解锁", cmdBody: nil, confirmMessage: "确定要远程解锁车辆吗？请确认车辆周围安全。")
    }

    // MARK: 找车（走即时通道）
    static func whistle() -> CommandSpec {
        CommandSpec(controlType: "WHISTLE", title: "鸣笛找车", cmdBody: nil, confirmMessage: nil)
    }

    static func flash() -> CommandSpec {
        CommandSpec(controlType: "FLASH", title: "闪灯找车", cmdBody: nil, confirmMessage: nil)
    }

    static func whistleFlash() -> CommandSpec {
        CommandSpec(controlType: "WHISTLE_FLASH", title: "鸣笛+闪灯", cmdBody: nil, confirmMessage: nil)
    }

    // MARK: 车窗 / 天窗
    static func windowClose() -> CommandSpec {
        CommandSpec(
            controlType: "WINDOW_CLOSE",
            title: "关闭全车窗",
            cmdBody: [("leftFront", .int(0)), ("leftBack", .int(0)), ("rightFront", .int(0)), ("rightBack", .int(0))],
            confirmMessage: nil
        )
    }

    static func sunroofClose() -> CommandSpec {
        // 官方 APP 拼写如此，勿改
        CommandSpec(controlType: "SKYLIGNT_CLOSE", title: "关闭天窗", cmdBody: [("skyLight", .int(0))], confirmMessage: nil)
    }

    // MARK: 发动机
    static func engineStart() -> CommandSpec {
        CommandSpec(
            controlType: "ENGINE_START",
            title: "远程启动",
            cmdBody: [("operationTime", .int(engineDefrostSeconds))],
            confirmMessage: "远程启动发动机并运行 15 分钟？请确保车辆停在通风安全处。"
        )
    }

    static func engineStop() -> CommandSpec {
        CommandSpec(controlType: "ENGINE_STOP", title: "远程熄火", cmdBody: nil, confirmMessage: "确定要远程熄火吗？")
    }

    // MARK: 远程空调（仅 BeanTech 平台有独立空调指令）
    static func acStart(temp: Int, minutes: Int = 15) -> CommandSpec {
        let t = min(31, max(17, temp))
        let mins = min(60, max(5, minutes))
        return CommandSpec(
            controlType: "AIR_CONDITIONER_START",
            title: "开启空调",
            cmdBody: [
                ("allowStartEng", .int(1)),
                ("operationTime", .int(mins * 60)),
                ("temperature", .int(t)),
            ],
            confirmMessage: "远程开启空调 \(t)℃（运行 \(mins) 分钟，燃油车允许自动启动发动机）？"
        )
    }

    static func acStop() -> CommandSpec {
        CommandSpec(controlType: "AIR_CONDITIONER_STOP", title: "关闭空调", cmdBody: nil, confirmMessage: nil)
    }

    // MARK: 除霜
    static func defrostFront(_ on: Bool) -> CommandSpec {
        if on {
            return CommandSpec(controlType: "DEFROST_FRONT_START", title: "前除霜开", cmdBody: [("operationTime", .int(engineDefrostSeconds))], confirmMessage: nil)
        }
        return CommandSpec(controlType: "DEFROST_FRONT_STOP", title: "前除霜关", cmdBody: nil, confirmMessage: nil)
    }

    static func defrostBack(_ on: Bool) -> CommandSpec {
        if on {
            return CommandSpec(controlType: "DEFROST_BACK_START", title: "后除霜开", cmdBody: [("operationTime", .int(engineDefrostSeconds))], confirmMessage: nil)
        }
        return CommandSpec(controlType: "DEFROST_BACK_STOP", title: "后除霜关", cmdBody: nil, confirmMessage: nil)
    }

    // MARK: 方向盘加热
    static func steerWheelHeat(_ on: Bool) -> CommandSpec {
        if on {
            return CommandSpec(controlType: "STEERING_WHEEL_HEATING", title: "方向盘加热开", cmdBody: [("operationTime", .int(comfortSeconds))], confirmMessage: nil)
        }
        return CommandSpec(controlType: "STEERING_WHEEL_HEATLESS", title: "方向盘加热关", cmdBody: nil, confirmMessage: nil)
    }

    // MARK: 座椅加热
    static func seatHeat(front: Bool, on: Bool) -> CommandSpec {
        let key = front ? "leftFront" : "rightFront"
        let name = front ? "主驾" : "副驾"
        if on {
            return CommandSpec(controlType: "SEAT_HEATING_START", title: "\(name)座椅加热开", cmdBody: [(key, .int(3)), ("operationTime", .int(comfortSeconds))], confirmMessage: nil)
        }
        return CommandSpec(controlType: "SEAT_HEATING_STOP", title: "\(name)座椅加热关", cmdBody: [(key, .int(0)), ("operationMode", .int(1))], confirmMessage: nil)
    }

    // MARK: 座椅通风
    static func seatVent(front: Bool, on: Bool) -> CommandSpec {
        let key = front ? "leftFront" : "rightFront"
        let name = front ? "主驾" : "副驾"
        if on {
            return CommandSpec(controlType: "SEAT_VENTILATION_START", title: "\(name)座椅通风开", cmdBody: [(key, .int(3)), ("operationTime", .int(comfortSeconds))], confirmMessage: nil)
        }
        return CommandSpec(controlType: "SEAT_VENTILATION_STOP", title: "\(name)座椅通风关", cmdBody: [(key, .int(0)), ("operationMode", .int(2))], confirmMessage: nil)
    }
}

/// AutoAI 通用指令通道的 cmdCode 映射（仅这些指令走非 BeanTech 通道时可用）。
enum AutoAICodes {
    static let map: [String: Int] = [
        "VEHICLE_UNLOCK": 1,
        "VEHICLE_LOCK": 2,
        "WINDOW_CLOSE": 3,
        "WHISTLE_FLASH": 5,
        "ENGINE_START": 15,
        "ENGINE_STOP": 16,
        "WHISTLE": 19,
        "FLASH": 20,
        "SKYLIGNT_CLOSE": 28,
    ]

    static let timelyControlTypes: Set<String> = ["WHISTLE", "FLASH", "WHISTLE_FLASH"]
}
