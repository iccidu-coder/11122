import Foundation

/// 有序 JSON 值类型：对象用「键值对数组」表达，以严格保留键顺序。
indirect enum JValue {
    case null
    case bool(Bool)
    case int(Int)
    case string(String)
    case array([JValue])
    case object([(String, JValue)])
}

/// 与官方服务端（System.Text.Json 默认风格）一致的紧凑 JSON 编码器。
/// - 无空格；键顺序按传入顺序
/// - 非 ASCII 按 UTF-16 转义成 \uXXXX（表情为代理对）
/// - `" & ' + < > `` 转义为 \uXXXX
/// - \b \t \n \f \r 用短转义，反斜杠转成 \\
/// 该编码结果直接参与业务签名，必须与原实现逐字节一致。
enum DotNetJSON {
    /// UTF-16 码元 / 标量里需要被转义的“HTML 敏感”字符（见原实现 _HTML_SENSITIVE）
    private static let htmlSensitive: Set<UInt32> = [0x22, 0x26, 0x27, 0x2B, 0x3C, 0x3E, 0x60]

    static func encode(_ value: JValue) -> String {
        switch value {
        case .null:
            return "null"
        case .bool(let b):
            return b ? "true" : "false"
        case .int(let i):
            return String(i)
        case .string(let s):
            return encodeString(s)
        case .array(let items):
            return "[" + items.map { encode($0) }.joined(separator: ",") + "]"
        case .object(let pairs):
            return "{" + pairs.map { encodeString($0.0) + ":" + encode($0.1) }.joined(separator: ",") + "}"
        }
    }

    private static func encodeString(_ value: String) -> String {
        var out = "\""
        for scalar in value.unicodeScalars {
            let code = scalar.value
            switch code {
            case 0x22:
                out += "\\u0022"
                continue
            case 0x5C:
                out += "\\\\"
                continue
            case 0x08:
                out += "\\b"
                continue
            case 0x09:
                out += "\\t"
                continue
            case 0x0A:
                out += "\\n"
                continue
            case 0x0C:
                out += "\\f"
                continue
            case 0x0D:
                out += "\\r"
                continue
            default:
                break
            }
            if (0x20...0x7E).contains(code) && !htmlSensitive.contains(code) {
                out.unicodeScalars.append(scalar)
            } else if code <= 0xFFFF {
                out += String(format: "\\u%04X", code)
            } else {
                let v = code - 0x10000
                let hi = 0xD800 + (v >> 10)
                let lo = 0xDC00 + (v & 0x3FF)
                out += String(format: "\\u%04X\\u%04X", hi, lo)
            }
        }
        out += "\""
        return out
    }
}

/// 把 Swift 原生字典/数组转换成有序 JValue 的便利方法（仅在需要按键顺序的场合使用）。
func jObject(_ pairs: [(String, JValue)]) -> JValue {
    .object(pairs)
}
