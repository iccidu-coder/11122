import Foundation
import SwiftUI
import Combine

/// 全局状态：登录会话、车辆、选中车、车况与远控发送。
@MainActor
final class AppModel: ObservableObject {
    @Published var session: GWMSession?
    @Published var vehicles: [Vehicle] = []
    @Published var selectedVin: String?
    @Published var status: VehicleStatus?
    @Published var lastUpdated: Date?
    @Published var isLoading = false
    @Published var isSending = false
    @Published var statusError: String?
    @Published var toast: String?
    @Published var acTemp: Int = 24 {
        didSet {
            if acTemp != oldValue {
                UserDefaults.standard.set(acTemp, forKey: SessionStore.acTempKey)
            }
        }
    }
    /// 远程空调 / 启动的运行时长（分钟，5~30，步进 5）
    @Published var acMinutes: Int = 15 {
        didSet {
            if acMinutes != oldValue {
                UserDefaults.standard.set(acMinutes, forKey: SessionStore.acMinutesKey)
            }
        }
    }
    /// BeanTech 车控凭证（securityPwd），来自设置页；仅保存在本机 Keychain
    @Published var beanTechCredential: String?
    /// 最近一次车况的原始 JSON（仅供设置页调试查看）
    @Published var rawStatusText: String?
    /// 远程操作记录（最新的在前，最多 30 条）
    @Published var commandHistory: [CommandLogEntry] = []
    /// 车辆外观（按 VIN 存本机）：车牌号、车身颜色
    @Published var plate: String = ""
    @Published var paintId: String = CarPaint.obsidian.rawValue

    private var client: GWMClient?
    private var toastTask: Task<Void, Never>?

    init() {
        self.session = SessionStore.loadSession()
        self.vehicles = SessionStore.loadVehicles()
        self.selectedVin = UserDefaults.standard.string(forKey: SessionStore.selectedVinKey)
        if let v = UserDefaults.standard.object(forKey: SessionStore.acTempKey) as? Int {
            self.acTemp = min(31, max(17, v))
        }
        let storedMinutes = UserDefaults.standard.integer(forKey: SessionStore.acMinutesKey)
        if storedMinutes > 0 {
            self.acMinutes = min(30, max(5, storedMinutes))
        }
        if let s = session {
            self.client = GWMClient(session: s)
        }
        if let vin = selectedVin, let cached = SessionStore.loadCachedStatus(vin: vin) {
            self.status = VehicleStatus.parse(cached)
            self.lastUpdated = SessionStore.loadCachedStatusDate(vin: vin)
            self.rawStatusText = AppModel.prettyJSON(cached)
        }
        self.beanTechCredential = SessionStore.loadBeanTechCredential()
        self.commandHistory = SessionStore.loadHistory()
        loadLook(for: selectedVin)
    }

    // MARK: - 车辆外观（按 VIN 存本机）

    private func loadLook(for vin: String?) {
        guard let vin = vin, !vin.isEmpty else {
            plate = ""
            paintId = CarPaint.obsidian.rawValue
            return
        }
        plate = UserDefaults.standard.string(forKey: "gwm.plate.\(vin)") ?? ""
        let storedPaint = UserDefaults.standard.string(forKey: "gwm.paint.\(vin)") ?? CarPaint.obsidian.rawValue
        paintId = CarPaint(rawValue: storedPaint) != nil ? storedPaint : CarPaint.obsidian.rawValue
    }

    /// 当前车身颜色
    var paint: CarPaint {
        CarPaint(rawValue: paintId) ?? .obsidian
    }

    /// 设置车牌号（空串表示清除；字母自动转大写，忽略空白）
    func setPlate(_ raw: String) {
        let cleaned = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: " ", with: "")
            .uppercased()
        plate = cleaned
        guard let vin = selectedVin, !vin.isEmpty else { return }
        if cleaned.isEmpty {
            UserDefaults.standard.removeObject(forKey: "gwm.plate.\(vin)")
        } else {
            UserDefaults.standard.set(cleaned, forKey: "gwm.plate.\(vin)")
        }
    }

    /// 设置车身颜色（CarPaint.rawValue）
    func setPaint(_ id: String) {
        guard CarPaint(rawValue: id) != nil else { return }
        paintId = id
        guard let vin = selectedVin, !vin.isEmpty else { return }
        UserDefaults.standard.set(id, forKey: "gwm.paint.\(vin)")
    }

    /// 把原始车况字典格式化为可读 JSON 文本。
    static func prettyJSON(_ raw: [String: Any]) -> String? {
        guard let data = try? JSONSerialization.data(withJSONObject: raw, options: [.prettyPrinted, .sortedKeys]) else { return nil }
        return String(data: data, encoding: .utf8)
    }

    private func recordHistory(title: String, success: Bool, detail: String) {
        let entry = CommandLogEntry(date: Date(), title: title, success: success, detail: detail)
        commandHistory.insert(entry, at: 0)
        if commandHistory.count > 30 { commandHistory = Array(commandHistory.prefix(30)) }
        SessionStore.saveHistory(commandHistory)
    }

    func clearHistory() {
        commandHistory = []
        SessionStore.saveHistory([])
    }

    var hasBeanTechCredential: Bool {
        !(beanTechCredential ?? "").isEmpty
    }

    /// 保存 / 清除 BeanTech 车控凭证（空串表示清除）。凭证必须是 64 位 base64 编码串。
    @discardableResult
    func setBeanTechCredential(_ raw: String) -> Bool {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty {
            SessionStore.clearBeanTechCredential()
            beanTechCredential = nil
            showToast("已清除车控凭证")
            return true
        }
        guard let normalized = SessionStore.normalizeBeanTechCredential(trimmed) else {
            showToast("凭证格式不对：应为 64 位编码凭证（不是 6 位车控密码）")
            return false
        }
        SessionStore.saveBeanTechCredential(normalized)
        beanTechCredential = normalized
        showToast("车控凭证已保存")
        return true
    }

    // MARK: - 派生状态

    var selectedVehicle: Vehicle? {
        vehicles.first { $0.vin == selectedVin }
    }

    var isLoggedIn: Bool {
        session?.loggedIn == true && selectedVin != nil
    }

    var needsVehicleSelection: Bool {
        session?.loggedIn == true && selectedVin == nil && !vehicles.isEmpty
    }

    var platform: GWPlatform {
        GWPlatform(raw: selectedVehicle?.platform ?? "")
    }

    // MARK: - 登录

    func requestCode(phone: String) async throws {
        let c = ensureClient(phone: phone)
        try await c.requestSMSCode(phone: phone)
        persistSession()
    }

    func login(phone: String, code: String) async throws {
        let c = ensureClient(phone: phone)
        let list = try await c.loginSMS(phone: phone, code: code)
        persistSession()
        vehicles = list
        SessionStore.saveVehicles(list)
        if list.count == 1, let only = list.first {
            selectVehicle(only)
        }
    }

    private func ensureClient(phone: String) -> GWMClient {
        if let c = client { return c }
        var s = session ?? GWMSession()
        s.phone = phone
        let c = GWMClient(session: s)
        client = c
        session = s
        return c
    }

    func selectVehicle(_ vehicle: Vehicle) {
        selectedVin = vehicle.vin
        UserDefaults.standard.set(vehicle.vin, forKey: SessionStore.selectedVinKey)
        if let cached = SessionStore.loadCachedStatus(vin: vehicle.vin) {
            status = VehicleStatus.parse(cached)
            lastUpdated = SessionStore.loadCachedStatusDate(vin: vehicle.vin)
            rawStatusText = AppModel.prettyJSON(cached)
        } else {
            status = nil
            lastUpdated = nil
            rawStatusText = nil
        }
        statusError = nil
        loadLook(for: vehicle.vin)
    }

    func logout() {
        SessionStore.clearAll()
        session = nil
        client = nil
        vehicles = []
        selectedVin = nil
        status = nil
        lastUpdated = nil
        statusError = nil
        toast = nil
        rawStatusText = nil
        commandHistory = []
        plate = ""
        paintId = CarPaint.obsidian.rawValue
    }

    private func persistSession() {
        if let s = client?.session ?? session {
            session = s
            SessionStore.saveSession(s)
        }
    }

    // MARK: - 刷新

    func handleBecameActive() async {
        guard isLoggedIn else { return }
        if vehicles.isEmpty { await refreshVehicles() }
        await refreshStatus()
    }

    func onHomeAppeared() async {
        if vehicles.isEmpty { await refreshVehicles() }
        await refreshStatus()
    }

    func refreshVehicles() async {
        guard let c = client else { return }
        do {
            let list = try await withRetry { try await c.fetchVehicles() }
            vehicles = list
            SessionStore.saveVehicles(list)
            persistSession()
            if let vin = selectedVin, !list.contains(where: { $0.vin == vin }), let first = list.first {
                selectVehicle(first)
            }
        } catch {
            // 保留缓存列表，不打断使用
        }
    }

    func refreshStatus() async {
        guard let c = client, let vin = selectedVin, !isLoading else { return }
        isLoading = true
        defer { isLoading = false }
        do {
            let raw = try await withRetry { try await c.fetchStatus(vin: vin) }
            status = VehicleStatus.parse(raw)
            lastUpdated = Date()
            statusError = nil
            rawStatusText = AppModel.prettyJSON(raw)
            SessionStore.saveCachedStatus(raw, vin: vin, date: Date())
            persistSession()
            if let mileage = status?.mileage {
                TripStore.shared.record(mileage: mileage)
            }
        } catch {
            let msg = error.localizedDescription
            let lower = msg.lowercased()
            // 请求被取消（切后台、下拉刷新打断等）不算错误，不打扰用户
            if lower.contains("cancelled") || lower.contains("canceled") || (error as NSError).code == NSURLErrorCancelled {
                return
            }
            statusError = msg
        }
    }

    /// 会话类错误（-101 会话失效 / 认证失败）时自动恢复后重试一次。
    private func withRetry<T>(_ operation: () async throws -> T) async throws -> T {
        do {
            return try await operation()
        } catch let e as GWMError {
            if case .auth(let msg) = e,
               msg.contains("会话") || msg.contains("-101") || msg.contains("认证失败") {
                if let c = client {
                    try await c.recoverSession()
                    persistSession()
                    return try await operation()
                }
            }
            throw e
        }
    }

    // MARK: - 远控

    func send(_ spec: CommandSpec) async {
        guard !isSending, let c = client, let vin = selectedVin else { return }
        isSending = true
        defer { isSending = false }
        do {
            let plat = platform
            _ = try await withRetry {
                try await c.sendCommand(vin: vin, spec: spec, platform: plat.rawString)
            }
            persistSession()
            recordHistory(title: spec.title, success: true, detail: "已发送，车辆执行约 10~30 秒")
            showToast("「\(spec.title)」已发送，车辆执行约 10~30 秒")
            Task { [weak self] in
                try? await Task.sleep(nanoseconds: 7_000_000_000)
                await self?.refreshStatus()
            }
        } catch {
            recordHistory(title: spec.title, success: false, detail: error.localizedDescription)
            showToast("发送失败：\(error.localizedDescription)")
        }
    }

    // MARK: - 其他

    func setACTemp(_ value: Int) {
        acTemp = min(31, max(17, value))
    }

    func setACMinutes(_ value: Int) {
        acMinutes = min(30, max(5, value))
    }

    func showToast(_ text: String) {
        toast = text
        toastTask?.cancel()
        toastTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 4_000_000_000)
            if !Task.isCancelled {
                self?.toast = nil
            }
        }
    }
}
