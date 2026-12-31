import Foundation

/// 三个服务的签名算法（算法与原实现逐字节对齐，向量见 Tests/ProtocolTests.swift）。
enum GWSign {
    // 密钥均来自 ha-gwm-ev / gwm_cn_ha 对官方 APP 的逆向结果
    static let defaultSecret32 = "E3*138%pb=GcflmhmsaA4WU^J-f&0Ofe"
    static let defaultSecret36 = "t8X_MybKFjp-Kg^mt99ALe-ArGzJE5mpCOra"
    static let beanTechAppKey = "7863128529"
    static let beanTechSecret = "21382b32fea1d5fa03813d806d2dd64f"
    static let autoAiCkey = "ea49a50f914b8d38af1c84809d302683"
    static let autoAiPrivateKey = "dad377585f566b548c961a418dcec41a"

    // MARK: - G-App（Sign 头）

    /// 派生密钥：时间戳奇偶决定 6x6 矩阵是否转置，再从时间戳/设备号/授权串里各取一段拼进去。
    static func derivedSecret(timestamp: String, deviceId: String, authorization: String) -> String {
        let ts = Int(timestamp.trimmingCharacters(in: .whitespaces)) ?? 0
        let index = (ts % 100_000) % 32
        var source = defaultSecret36
        if ts & 1 == 1 {
            // 奇数时间戳：6x6 矩阵转置
            let chars = Array(defaultSecret36)
            var transposed = ""
            for column in 0..<6 {
                for row in 0..<6 {
                    transposed.append(chars[row * 6 + column])
                }
            }
            source = transposed
        }
        let repeated = Array(source + source)
        let secretSelection = String(repeated[index..<(index + 6)])

        let deviceOffset = ts % 8
        let deviceChars = Array(deviceId)
        let deviceSelection: String
        if deviceChars.count >= deviceOffset + 6 {
            deviceSelection = String(deviceChars[deviceOffset..<(deviceOffset + 6)])
        } else {
            deviceSelection = ""
        }

        let authChars = Array(authorization.trimmingCharacters(in: .whitespacesAndNewlines))
        let authSelection = authChars.count > 9 ? String(authChars[3..<9]) : ""

        return defaultSecret32 + secretSelection + deviceSelection + authSelection
    }

    static func defaultSign(method: String, url: String, rawBody: String?, headers: [String: String]) -> String {
        let timestamp = headers["Timestamp"] ?? ""
        let authorization = headers["Authorization"] ?? ""
        let deviceId = headers["DeviceId"] ?? ""
        let upperMethod = method.uppercased()
        var canonical = upperMethod + url
        let names = ["AppId", "Authorization", "DeviceId", "NoteId", "SourceApp", "SourceAppVer", "SourceType", "Timestamp"]
        for name in names {
            canonical += "\(name.lowercased()):\(headers[name] ?? "")"
        }
        if upperMethod != "GET" {
            canonical += "json=" + (rawBody ?? "")
        }
        canonical += derivedSecret(timestamp: timestamp, deviceId: deviceId, authorization: authorization)
        return GWCrypto.sha256Hex(canonical)
    }

    // MARK: - BeanTech（bt-auth-sign 头）

    /// Java URLEncoder 风格编码：ASCII 字母数字与 -_.* 保留，空格→+，其余 %XX（大写）。
    static func javaUrlEncode(_ value: String) -> String {
        var out = ""
        for byte in value.utf8 {
            let isAlnum = (byte >= 0x30 && byte <= 0x39) || (byte >= 0x41 && byte <= 0x5A) || (byte >= 0x61 && byte <= 0x7A)
            if isAlnum || byte == 0x2D || byte == 0x5F || byte == 0x2E || byte == 0x2A {
                out.unicodeScalars.append(Unicode.Scalar(byte))
            } else if byte == 0x20 {
                out.append("+")
            } else {
                out += String(format: "%%%02X", byte)
            }
        }
        return out
    }

    static func beanTechSign(method: String, path: String, nonce: String, timestamp: String, parameter: String) -> String {
        let decodedPath = "/" + path.split(separator: "/").map { part -> String in
            let s = String(part)
            return s.removingPercentEncoding ?? s
        }.joined(separator: "/")
        let authorization = "bt-auth-appkey:\(beanTechAppKey)bt-auth-nonce:\(nonce)bt-auth-timestamp:\(timestamp)"
        var encoded = javaUrlEncode(method.uppercased() + decodedPath + authorization + parameter + beanTechSecret)
        for ws in ["+", "%20", "%0A", "%09", "%0D"] {
            encoded = encoded.replacingOccurrences(of: ws, with: "")
        }
        return GWCrypto.sha256Hex(encoded)
    }

    // MARK: - AutoAI（sign 头，HMAC-SHA1）

    static func autoAiSign(timestamp: String) -> String {
        let key = "C_KEY=\(autoAiCkey)&API_KEY=\(autoAiPrivateKey)"
        let message = "SIGN_BODY=[]&SIGN_TIME=\(timestamp)"
        return GWCrypto.hmacSHA1Base64(key: key, message: message)
    }
}
