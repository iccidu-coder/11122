import Foundation
import Security

/// 本机持久化：会话走 Keychain，车辆列表/选中车辆/空调温度/最近车况走 UserDefaults。
enum SessionStore {
    static let service = "com.gwmkey.session"
    static let account = "session"

    static let vehiclesKey = "gwm.vehicles"
    static let selectedVinKey = "gwm.selectedVin"
    static let acTempKey = "gwm.acTemp"
    static let acMinutesKey = "gwm.acMinutes"
    static let phoneKey = "gwm.phone"
    static let historyKey = "gwm.commandHistory"

    // MARK: 会话（Keychain）

    static func saveSession(_ session: GWMSession) {
        guard let data = try? JSONEncoder().encode(session) else { return }
        Keychain.set(data, service: service, account: account)
    }

    static func loadSession() -> GWMSession? {
        guard let data = Keychain.get(service: service, account: account) else { return nil }
        return try? JSONDecoder().decode(GWMSession.self, from: data)
    }

    static func clearSession() {
        Keychain.delete(service: service, account: account)
    }

    // MARK: - BeanTech 车控凭证（securityPwd，由 6 位车控密码离线编码得到）

    static let credentialAccount = "beanTechCredential"

    static func saveBeanTechCredential(_ credential: String) {
        let trimmed = credential.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            clearBeanTechCredential()
            return
        }
        Keychain.set(Data(trimmed.utf8), service: service, account: credentialAccount)
    }

    static func loadBeanTechCredential() -> String? {
        guard let data = Keychain.get(service: service, account: credentialAccount),
              let text = String(data: data, encoding: .utf8),
              !text.isEmpty else { return nil }
        return text
    }

    static func clearBeanTechCredential() {
        Keychain.delete(service: service, account: credentialAccount)
    }

    // MARK: 车辆

    static func saveVehicles(_ vehicles: [Vehicle]) {
        if let data = try? JSONEncoder().encode(vehicles) {
            UserDefaults.standard.set(data, forKey: vehiclesKey)
        }
    }

    static func loadVehicles() -> [Vehicle] {
        guard let data = UserDefaults.standard.data(forKey: vehiclesKey) else { return [] }
        return (try? JSONDecoder().decode([Vehicle].self, from: data)) ?? []
    }

    // MARK: 车况缓存

    static func saveCachedStatus(_ raw: [String: Any], vin: String, date: Date) {
        if let data = try? JSONSerialization.data(withJSONObject: raw) {
            UserDefaults.standard.set(data, forKey: "gwm.status.\(vin)")
        }
        UserDefaults.standard.set(date.timeIntervalSince1970, forKey: "gwm.status.date.\(vin)")
    }

    static func loadCachedStatus(vin: String) -> [String: Any]? {
        guard let data = UserDefaults.standard.data(forKey: "gwm.status.\(vin)") else { return nil }
        return (try? JSONSerialization.jsonObject(with: data)) as? [String: Any]
    }

    static func loadCachedStatusDate(vin: String) -> Date? {
        let t = UserDefaults.standard.double(forKey: "gwm.status.date.\(vin)")
        return t > 0 ? Date(timeIntervalSince1970: t) : nil
    }

    // MARK: 操作记录

    static func saveHistory(_ entries: [CommandLogEntry]) {
        if let data = try? JSONEncoder().encode(entries) {
            UserDefaults.standard.set(data, forKey: historyKey)
        }
    }

    static func loadHistory() -> [CommandLogEntry] {
        guard let data = UserDefaults.standard.data(forKey: historyKey) else { return [] }
        return (try? JSONDecoder().decode([CommandLogEntry].self, from: data)) ?? []
    }

    // MARK: 清空

    static func clearAll() {
        clearSession()
        let d = UserDefaults.standard
        if let vin = d.string(forKey: selectedVinKey) {
            d.removeObject(forKey: "gwm.status.\(vin)")
            d.removeObject(forKey: "gwm.status.date.\(vin)")
        }
        d.removeObject(forKey: vehiclesKey)
        d.removeObject(forKey: selectedVinKey)
        d.removeObject(forKey: phoneKey)
        d.removeObject(forKey: historyKey)
    }
}

/// 极简 Keychain 封装（generic password）。
enum Keychain {
    static func set(_ data: Data, service: String, account: String) {
        let base: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
        ]
        SecItemDelete(base as CFDictionary)
        var attrs = base
        attrs[kSecValueData as String] = data
        attrs[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlock
        _ = SecItemAdd(attrs as CFDictionary, nil)
    }

    static func get(service: String, account: String) -> Data? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne,
        ]
        var item: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &item)
        guard status == errSecSuccess else { return nil }
        return item as? Data
    }

    static func delete(service: String, account: String) {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
        ]
        SecItemDelete(query as CFDictionary)
    }
}
