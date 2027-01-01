import Foundation

// MARK: - 基础解析工具

/// 与 Python 版 _parse_value_unit / _str_to_bool 等语义对齐的解析辅助。
enum Parse {
    static func lowercased(_ value: Any) -> Any {
        if let dict = value as? [String: Any] {
            var out: [String: Any] = [:]
            for (k, v) in dict {
                out[k.lowercased()] = lowercased(v)
            }
            return out
        }
        if let arr = value as? [Any] {
            return arr.map { lowercased($0) }
        }
        return value
    }

    static func lowercasedDict(_ value: Any?) -> [String: Any] {
        guard let value = value else { return [:] }
        return lowercased(value) as? [String: Any] ?? [:]
    }

    /// 大小写不敏感取字段。
    static func ciGet(_ obj: Any?, _ name: String) -> Any? {
        guard let dict = obj as? [String: Any] else { return nil }
        let folded = name.lowercased()
        for (k, v) in dict where k.lowercased() == folded {
            return v
        }
        return nil
    }

    static func stringValue(_ any: Any?) -> String? {
        guard let any = any, !(any is NSNull) else { return nil }
        if let s = any as? String { return s }
        if let n = any as? NSNumber {
            let d = n.doubleValue
            if d == d.rounded() && abs(d) < 1e15 {
                return String(n.int64Value)
            }
            return n.stringValue
        }
        return nil
    }

    static func doubleValue(_ any: Any?) -> Double? {
        guard let any = any, !(any is NSNull) else { return nil }
        if let n = any as? NSNumber { return n.doubleValue }
        if let s = any as? String { return Double(s.trimmingCharacters(in: .whitespaces)) }
        return nil
    }

    /// "273,kPa" / "77,L" / 数字 → 纯数值；"--" / null 等 → nil。
    static func valueUnit(_ any: Any?) -> Double? {
        guard let any = any, !(any is NSNull) else { return nil }
        if let n = any as? NSNumber { return n.doubleValue }
        guard let s0 = any as? String else { return nil }
        let s = s0.trimmingCharacters(in: .whitespaces)
        if s.isEmpty || s == "--" || s.lowercased() == "null" { return nil }
        let head = s.components(separatedBy: ",").first ?? s
        return Double(head.trimmingCharacters(in: .whitespaces))
    }

    private static func boolFromString(_ s: String, trueVals: [String], falseVals: [String]) -> Bool? {
        if s.isEmpty || s == "--" || s == "null" || s == "NULL" { return nil }
        if trueVals.contains(s) { return true }
        if falseVals.contains(s) { return false }
        return nil
    }

    static func boolValue(_ any: Any?, trueVals: [String] = ["1"], falseVals: [String] = ["0"]) -> Bool? {
        guard let any = any, !(any is NSNull) else { return nil }
        if let n = any as? NSNumber {
            return boolFromString(String(n.intValue), trueVals: trueVals, falseVals: falseVals)
        }
        if let s = any as? String {
            return boolFromString(s.trimmingCharacters(in: .whitespaces), trueVals: trueVals, falseVals: falseVals)
        }
        return nil
    }

    /// "0"=已锁(True)、"1"=未锁(False)。
    static func invertedBool(_ any: Any?) -> Bool? {
        guard let any = any, !(any is NSNull) else { return nil }
        if let n = any as? NSNumber { return n.intValue == 0 }
        guard let s0 = any as? String else { return nil }
        let s = s0.trimmingCharacters(in: .whitespaces)
        if s.isEmpty || s == "--" || s == "null" || s == "NULL" { return nil }
        if s == "0" { return true }
        if s == "1" { return false }
        return nil
    }

    /// 车窗/天窗位置字段：等于 closedVal 视为关闭，其余有效值视为打开。
    static func isOpen(_ any: Any?, closedVal: String) -> Bool? {
        guard let any = any, !(any is NSNull) else { return nil }
        let s: String
        if let n = any as? NSNumber {
            s = String(n.intValue)
        } else if let str = any as? String {
            s = str.trimmingCharacters(in: .whitespaces)
        } else {
            return nil
        }
        if s.isEmpty || s == "--" || s == "null" || s == "NULL" { return nil }
        if s == closedVal { return false }
        return true
    }

    static func first(_ values: Any?...) -> Any? {
        for v in values {
            if let v = v, !(v is NSNull) { return v }
        }
        return nil
    }
}

// MARK: - 车辆

struct Vehicle: Codable, Identifiable, Hashable {
    let vin: String
    let modelName: String?
    let seriesName: String?
    let nickname: String?
    let brandName: String?
    let platform: String

    var id: String { vin }

    var displayName: String {
        if let n = nickname, !n.isEmpty { return n }
        if let s = seriesName, !s.isEmpty { return s }
        if let m = modelName, !m.isEmpty { return m }
        return "我的座驾"
    }

    var summary: String {
        [brandName, seriesName, modelName]
            .compactMap { $0 }
            .filter { !$0.isEmpty }
            .joined(separator: " · ")
    }
}

func maskedVin(_ vin: String) -> String {
    vin.count > 6 ? "•••• " + String(vin.suffix(6)) : vin
}

func maskedPhone(_ phone: String) -> String {
    guard phone.count == 11 else { return phone }
    let head = phone.prefix(3)
    let tail = phone.suffix(4)
    return "\(head) **** \(tail)"
}

// MARK: - 车辆平台

/// 车辆归属平台决定远控走哪条通道：
/// - beantech → BeanTech 网关 T5/sendCmd（支持全部指令）
/// - navinfo / gtsp / 其他 → AutoAI 通用指令通道（仅 9 条基础指令，无独立空调/舒适类）
struct GWPlatform: Equatable {
    enum Kind: Equatable {
        case beanTech
        case navinfo
        case gtsp
        case unknown
    }

    let kind: Kind
    let rawString: String

    init(raw: String) {
        let v = raw.trimmingCharacters(in: .whitespaces).lowercased()
        rawString = v
        switch v {
        case "beantech":
            kind = .beanTech
        case "navinfo":
            kind = .navinfo
        case "gtsp":
            kind = .gtsp
        default:
            kind = .unknown
        }
    }

    var usesBeanTech: Bool { kind == .beanTech }

    /// gtsp 平台没有空调专用指令：开空调 = 远程启动发动机，关空调 = 远程熄火。
    var mapsACToEngine: Bool { kind == .gtsp }

    /// 仅 BeanTech 通道支持独立空调 / 除霜 / 座椅 / 方向盘加热等舒适类指令。
    var supportsComfortCommands: Bool { kind == .beanTech }

    var displayName: String {
        switch kind {
        case .beanTech: return "BeanTech"
        case .navinfo: return "NavInfo"
        case .gtsp: return "GTSP"
        case .unknown: return rawString.isEmpty ? "未知" : rawString
        }
    }
}

// MARK: - 车况

/// 车况全量字段（与 gwm_cn_ha 的 parse_vehicle_status 字段一一对应）。
struct VehicleStatus: Equatable {
    var acquisitionTime: Double?
    var gpsSwitchOn: Bool?
    var tboxStatus: String?
    var fuelGauge: Double?
    var fuelVolume: Double?
    var fuelRange: Double?
    var batteryPercent: Double?
    var mileage: Double?
    var evRange: Double?
    var avgFuelConsumption: Double?
    var avgEnergyConsumption: Double?
    var batteryVoltage: Double?
    var cabinTemp: Double?
    var engineState: String?
    var powerState: String?
    var gear: String?
    var doorsLocked: Bool?
    var doorFrontLeft: Bool?
    var doorFrontRight: Bool?
    var doorRearLeft: Bool?
    var doorRearRight: Bool?
    var doorTrunk: Bool?
    var hood: Bool?
    var windowFrontLeft: Bool?
    var windowFrontRight: Bool?
    var windowRearLeft: Bool?
    var windowRearRight: Bool?
    var sunroof: Bool?
    var windshieldHeat: Bool?
    var airConditioner: Bool?
    var acAutoMode: Bool?
    var frontDefroster: Bool?
    var rearDefroster: Bool?
    var lowBeam: Bool?
    var highBeam: Bool?
    var steerWheelHeat: Bool?
    var cabinClean: Bool?
    var seatHeatDriver: Bool?
    var seatVentDriver: Bool?
    var seatHeatPassenger: Bool?
    var seatVentPassenger: Bool?
    var seatHeatRearLeft: Bool?
    var seatHeatRearRight: Bool?
    var tirePressureFL: Double?
    var tirePressureFR: Double?
    var tirePressureRL: Double?
    var tirePressureRR: Double?
    var tirePressureAlarmFL: Bool?
    var tirePressureAlarmFR: Bool?
    var tirePressureAlarmRL: Bool?
    var tirePressureAlarmRR: Bool?
    var tireTempFL: Double?
    var tireTempFR: Double?
    var tireTempRL: Double?
    var tireTempRR: Double?
    var antitheft: Bool?
    var oilAlarm: Bool?

    init() {}

    var engineText: String {
        switch engineState ?? "" {
        case "0": return "熄火"
        case "1": return "启动中"
        case "2": return "运行中"
        default: return "未知"
        }
    }

    var lockText: String {
        if let locked = doorsLocked { return locked ? "已锁" : "未锁" }
        return "未知"
    }

    var acText: String {
        if let on = airConditioner { return on ? "开启" : "关闭" }
        return "未知"
    }

    var anyTirePressureAlarm: Bool {
        [tirePressureAlarmFL, tirePressureAlarmFR, tirePressureAlarmRL, tirePressureAlarmRR].contains(true)
    }

    static func parse(_ raw: [String: Any]) -> VehicleStatus {
        let data = Parse.lowercasedDict(raw)
        var info = VehicleStatus()
        guard !data.isEmpty else { return info }
        let vs = data["vehiclestatusinfo"] as? [String: Any] ?? [:]

        // 顶级字段（v3.0/gtsp 会把油表/GPS/TBOX 挪进 vehicleStatusInfo）
        info.acquisitionTime = Parse.doubleValue(Parse.first(data["acquisitiontime"], vs["acquisitiontime"]))
        info.gpsSwitchOn = Parse.boolValue(Parse.first(vs["gpsswitchon"], data["gpsswitchon"]))
        info.tboxStatus = Parse.stringValue(Parse.first(data["tboxstatus"], vs["tboxstate"], vs["tboxstatus"]))
        info.fuelGauge = Parse.valueUnit(Parse.first(vs["oilqty"], data["oilqty"]))

        // 油电
        info.fuelVolume = Parse.valueUnit(vs["remainoil"])
        info.fuelRange = Parse.valueUnit(vs["premileage"])
        info.batteryPercent = Parse.valueUnit(vs["remainelectricpercent"])
        info.mileage = Parse.valueUnit(vs["mileage"])
        let charge = vs["charge"] as? [String: Any] ?? [:]
        info.evRange = Parse.valueUnit(charge["evcontnsdistance"])
        info.avgFuelConsumption = Parse.valueUnit(vs["avgfuelconse"])
        info.avgEnergyConsumption = Parse.valueUnit(vs["avrgegycns"])
        info.batteryVoltage = Parse.valueUnit(vs["bmspackvolt"])

        // 温度与动力
        info.cabinTemp = Parse.valueUnit(Parse.first(vs["cbntemp"], vs["incartemperature"]))
        info.engineState = Parse.stringValue(vs["enginests"])
        info.powerState = Parse.stringValue(vs["power"])
        info.gear = Parse.stringValue(Parse.first(vs["hcugearsts"], vs["gearsts"]))

        // 门锁
        let door = vs["door"] as? [String: Any] ?? [:]
        info.doorsLocked = Parse.invertedBool(vs["escllocksts"])
        if info.doorsLocked == nil {
            info.doorsLocked = Parse.invertedBool(door["maindrvedoorlocksts"])
        }

        // 车门
        info.doorFrontLeft = Parse.boolValue(door["maindrvedoorsts"])
        info.doorFrontRight = Parse.boolValue(door["vicedoorsts"])
        info.doorRearLeft = Parse.boolValue(door["lbdoorsts"])
        info.doorRearRight = Parse.boolValue(door["rbdoorsts"])
        info.doorTrunk = Parse.boolValue(Parse.first(door["backdoorsts"], door["tailgateopenupsts"]))
        info.hood = Parse.boolValue(vs["enginedoorsts"])

        // 车窗 / 天窗
        let windows = vs["windows"] as? [String: Any] ?? [:]
        info.windowFrontLeft = Parse.isOpen(windows["lfwinposnsts"], closedVal: "1")
        info.windowFrontRight = Parse.isOpen(windows["rfwinposnsts"], closedVal: "1")
        info.windowRearLeft = Parse.isOpen(windows["lbwinposnsts"], closedVal: "1")
        info.windowRearRight = Parse.isOpen(windows["rbwinposnsts"], closedVal: "1")
        info.sunroof = Parse.isOpen(windows["skylightsts"], closedVal: "3")
        info.windshieldHeat = Parse.boolValue(windows["fwinheatsts"])

        // 空调 / 除霜
        info.airConditioner = Parse.boolValue(vs["airconditionsts"])
        info.acAutoMode = Parse.boolValue(Parse.first(vs["airconditionautomodenasts"], vs["acautomodests"]))
        info.frontDefroster = Parse.boolValue(vs["frontfrost"])
        info.rearDefroster = Parse.boolValue(vs["backfrost"])

        // 灯光
        let lighting = vs["lighting"] as? [String: Any] ?? [:]
        info.lowBeam = Parse.boolValue(lighting["nearbeamsts"])
        info.highBeam = Parse.boolValue(lighting["farbeamsts"])

        // 座椅 / 方向盘
        info.steerWheelHeat = Parse.boolValue(Parse.first(vs["steerwheelheat"], vs["steerwheelheatdsts"]))
        info.cabinClean = Parse.boolValue(vs["cabinclean"])
        let seat = vs["seat"] as? [String: Any] ?? [:]
        info.seatHeatDriver = Parse.boolValue(seat["maindriverseatheatsts"])
        info.seatVentDriver = Parse.boolValue(seat["maindriverseatventsts"])
        info.seatHeatPassenger = Parse.boolValue(seat["viceseatheatsts"])
        info.seatVentPassenger = Parse.boolValue(seat["viceseatventsts"])
        info.seatHeatRearLeft = Parse.boolValue(seat["lbseatheatsts"])
        info.seatHeatRearRight = Parse.boolValue(seat["rbseatheatsts"])

        // 胎压 / 胎温
        let tirePress = vs["tirepress"] as? [String: Any] ?? [:]
        info.tirePressureFL = Parse.valueUnit(tirePress["lftirepressval"])
        info.tirePressureFR = Parse.valueUnit(tirePress["rftirepressval"])
        info.tirePressureRL = Parse.valueUnit(tirePress["lbtirepressval"])
        info.tirePressureRR = Parse.valueUnit(tirePress["rbtirepressval"])
        info.tirePressureAlarmFL = Parse.boolValue(Parse.first(tirePress["lftirepressindcrsts"], tirePress["lftirepresssts"]))
        info.tirePressureAlarmFR = Parse.boolValue(Parse.first(tirePress["rftirepressindcrsts"], tirePress["rftirepresssts"]))
        info.tirePressureAlarmRL = Parse.boolValue(Parse.first(tirePress["lbtirepressindcrsts"], tirePress["lbtirepresssts"]))
        info.tirePressureAlarmRR = Parse.boolValue(Parse.first(tirePress["rbtirepressindcrsts"], tirePress["rbtirepresssts"]))
        let tireTemp = vs["tiretemp"] as? [String: Any] ?? [:]
        info.tireTempFL = Parse.valueUnit(tireTemp["lftiretempval"])
        info.tireTempFR = Parse.valueUnit(tireTemp["rftiretempval"])
        info.tireTempRL = Parse.valueUnit(tireTemp["lbtiretempval"])
        info.tireTempRR = Parse.valueUnit(tireTemp["rbtiretempval"])

        // 安全
        info.antitheft = Parse.boolValue(vs["vehicleantitheftstatus"])
        info.oilAlarm = Parse.boolValue(vs["oilalarmsts"])
        return info
    }
}

// MARK: - 操作记录

/// 一条远控操作记录（本地保存，用于首页「最近操作」与设置页历史）。
struct CommandLogEntry: Codable, Identifiable, Equatable {
    var id: UUID = UUID()
    let date: Date
    let title: String
    let success: Bool
    let detail: String
}

// MARK: - 车况提醒

extension VehicleStatus {
    /// 需要用户留意的异常/未关提醒（不含车锁状态，车锁在首页顶部单独强调）。
    var warnings: [String] {
        var out: [String] = []
        if doorFrontLeft == true || doorFrontRight == true || doorRearLeft == true || doorRearRight == true {
            out.append("车门未关")
        }
        if doorTrunk == true { out.append("后备箱未关") }
        if hood == true { out.append("引擎盖未关") }
        if windowFrontLeft == true || windowFrontRight == true || windowRearLeft == true || windowRearRight == true {
            out.append("车窗未关")
        }
        if sunroof == true { out.append("天窗未关") }
        if anyTirePressureAlarm { out.append("胎压异常") }
        if oilAlarm == true { out.append("油量报警") }
        if let f = fuelVolume, f > 0, f < 8 { out.append("油量偏低") }
        return out
    }
}
