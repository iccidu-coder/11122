import Foundation
import CommonCrypto
import CryptoKit
import Security

enum GWMError: Error, LocalizedError {
    case crypto(String)
    case auth(String)
    case riskControl(String)
    case network(String)
    case schema(String)

    var errorDescription: String? {
        switch self {
        case .crypto(let m):
            return "加密错误：\(m)"
        case .auth(let m):
            return m
        case .riskControl(let m):
            return m
        case .network(let m):
            return m
        case .schema(let m):
            return m
        }
    }
}

/// 协议用到的全部密码学原语（与开源实现 gwm_cn_ha / ha-gwm-ev 对齐）。
enum GWCrypto {
    /// G-App 的 G_A 信封密码（keyId 1 / 2）
    static let gAppPasswords: [Int: String] = [
        1: "Qin.1^0123456789abcdef0123456789abcdef0123456789abcdef012345cdef",
        2: "Gwn*9$0123456789abcdef0123456789abcdef0189abcdef0123456789abcdef",
    ]
    static let saltedPrefix = Data("Salted__".utf8)

    // MARK: - 摘要 / MAC

    static func sha256Hex(_ string: String) -> String {
        sha256Hex(Data(string.utf8))
    }

    static func sha256Hex(_ data: Data) -> String {
        SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
    }

    static func md5Data(_ data: Data) -> Data {
        var digest = [UInt8](repeating: 0, count: Int(CC_MD5_DIGEST_LENGTH))
        data.withUnsafeBytes { raw in
            _ = CC_MD5(raw.baseAddress, CC_LONG(data.count), &digest)
        }
        return Data(digest)
    }

    static func md5Hex(_ string: String) -> String {
        md5Data(Data(string.utf8)).map { String(format: "%02x", $0) }.joined()
    }

    static func hmacSHA1Base64(key: String, message: String) -> String {
        let auth = HMAC<Insecure.SHA1>.authenticationCode(
            for: Data(message.utf8),
            using: SymmetricKey(data: Data(key.utf8))
        )
        return Data(auth).base64EncodedString()
    }

    // MARK: - OpenSSL EVP_BytesToKey 兼容的密钥派生

    /// derived[:32] = AES-256 key，derived[32:48] = IV（与原实现一致，用 MD5 迭代）
    static func deriveKeyIV(password: String, salt: Data) -> (key: Data, iv: Data) {
        let pw = Data(password.utf8)
        var derived = Data()
        var previous = Data()
        while derived.count < 48 {
            var input = Data()
            input.append(previous)
            input.append(pw)
            input.append(salt)
            previous = md5Data(input)
            derived.append(previous)
        }
        let key = Data(derived.prefix(32))
        let iv = Data(derived.dropFirst(32).prefix(16))
        return (key, iv)
    }

    // MARK: - AES-CBC / PKCS7

    static func aesCBC(encrypt: Bool, key: Data, iv: Data, data: Data) throws -> Data {
        let outLength = data.count + kCCBlockSizeAES128
        var output = Data(count: outLength)
        var moved = 0
        let status: CCCryptorStatus = output.withUnsafeMutableBytes { outBytes in
            data.withUnsafeBytes { inBytes in
                key.withUnsafeBytes { keyBytes in
                    iv.withUnsafeBytes { ivBytes in
                        CCCrypt(
                            CCOperation(encrypt ? kCCEncrypt : kCCDecrypt),
                            CCAlgorithm(kCCAlgorithmAES),
                            CCOptions(kCCOptionPKCS7Padding),
                            keyBytes.baseAddress,
                            key.count,
                            ivBytes.baseAddress,
                            inBytes.baseAddress,
                            data.count,
                            outBytes.baseAddress,
                            outLength,
                            &moved
                        )
                    }
                }
            }
        }
        guard status == kCCSuccess else {
            throw GWMError.crypto("AES 调用失败 status=\(status)")
        }
        return Data(output.prefix(moved))
    }

    // MARK: - G_A 信封

    /// 把明文包成 "G_A(base64(Salted__+salt+cipher),keyId)"。
    /// salt 参数仅用于单元测试固定向量，正式调用传 nil 走随机 8 字节。
    static func encryptGA(_ plaintext: String, keyId: Int = 1, salt: Data? = nil) throws -> String {
        guard let password = gAppPasswords[keyId] else {
            throw GWMError.crypto("未知 G_A keyId \(keyId)")
        }
        let saltData = salt ?? randomBytes(8)
        let (key, iv) = deriveKeyIV(password: password, salt: saltData)
        let cipher = try aesCBC(encrypt: true, key: key, iv: iv, data: Data(plaintext.utf8))
        var payload = saltedPrefix
        payload.append(saltData)
        payload.append(cipher)
        return "G_A(\(payload.base64EncodedString()),\(keyId))"
    }

    /// 解开 G_A 信封；不是信封的普通文本原样返回。
    static func decryptGA(_ wrapped: String) throws -> String {
        guard wrapped.hasPrefix("G_A("), wrapped.hasSuffix(")") else { return wrapped }
        let inner = String(wrapped.dropFirst(4).dropLast())
        guard let sep = inner.lastIndex(of: ","),
              let keyId = Int(inner[inner.index(after: sep)...]),
              let password = gAppPasswords[keyId] else {
            throw GWMError.schema("G_A 信封格式错误")
        }
        let b64 = inner[..<sep].filter { !$0.isWhitespace }
        guard let raw = Data(base64Encoded: String(b64)),
              raw.count >= 32,
              raw.count % 16 == 0,
              Data(raw.prefix(8)) == saltedPrefix else {
            throw GWMError.schema("G_A 载荷格式错误")
        }
        let salt = Data(raw[8..<16])
        let cipher = Data(raw[16...])
        let (key, iv) = deriveKeyIV(password: password, salt: salt)
        let plain = try aesCBC(encrypt: false, key: key, iv: iv, data: cipher)
        guard let text = String(data: plain, encoding: .utf8) else {
            throw GWMError.schema("G_A 解密结果不是 UTF-8")
        }
        return text
    }

    // MARK: - 随机

    static func randomBytes(_ count: Int) -> Data {
        var data = Data(count: count)
        let status = data.withUnsafeMutableBytes { buf -> Int32 in
            guard let base = buf.baseAddress else { return -1 }
            return SecRandomCopyBytes(kSecRandomDefault, count, base)
        }
        if status != errSecSuccess {
            // 极端情况下的兜底（不应发生）
            return Data((0..<count).map { _ in UInt8.random(in: 0...255) })
        }
        return data
    }

    static func randomHex(_ byteCount: Int) -> String {
        randomBytes(byteCount).map { String(format: "%02x", $0) }.joined()
    }
}

/// RFC 3986 百分号编码（只保留字母、数字和 -_.~），等价于 Python quote(x, safe="")
func percentEncodeRFC3986(_ value: String) -> String {
    var allowed = CharacterSet()
    allowed.insert(charactersIn: "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_.~")
    return value.addingPercentEncoding(withAllowedCharacters: allowed) ?? value
}
