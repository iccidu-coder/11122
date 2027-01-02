import Foundation
import Security

/// 登录会话（全部字段可序列化，持久化到 Keychain）。
struct GWMSession: Codable, Equatable {
    var deviceId: String
    var gToken: String?
    var gRefreshToken: String?
    var ssoToken: String?
    var ptToken: String?
    var userId: String?
    var beanId: String?
    var btAccessToken: String?
    var btRefreshToken: String?
    var btBeanId: String?
    var autoTokenId: String?
    var autoUserId: String?
    var phone: String?

    init(deviceId: String = GWMSession.newDeviceId()) {
        self.deviceId = deviceId
    }

    /// 32 位大写十六进制随机设备号（与官方 APP 的 DeviceId 形态一致）
    static func newDeviceId() -> String {
        GWCrypto.randomBytes(16).map { String(format: "%02X", $0) }.joined()
    }

    var hasGApp: Bool {
        !(gToken ?? "").isEmpty && !(gRefreshToken ?? "").isEmpty && !(userId ?? "").isEmpty
    }

    var loggedIn: Bool {
        hasGApp
            && !(beanId ?? "").isEmpty
            && !(btAccessToken ?? "").isEmpty
            && !(autoTokenId ?? "").isEmpty
            && !(autoUserId ?? "").isEmpty
    }
}

/// 长城中国区协议客户端：短信登录 → 三段式会话初始化 → 车况查询 / 远控。
/// 协议移植自开源项目 chaosl1996/gwm_cn_ha（其协议逆向来自 moryoav/ha-gwm-ev）。
final class GWMClient {
    // MARK: 端点与常量
    static let gAppBase = "https://gapp-api.gwmapp-h.com/"
    static let beanTechBase = "https://gw-app-gateway.gwmapp-h.com"
    static let autoAiDirect = "https://ti.gwm.com.cn:8443/tsp/ead"

    static let smsRequestURL = "https://gapp-api.gwmapp-h.com/api-guser/v5/user/login-sms/send"
    static let smsLoginURL = "https://gapp-api.gwmapp-h.com/api-guser/v5/user/sms-login"
    static let refreshURL = "https://gapp-api.gwmapp-h.com/api-guser/v5/token/refresh"
    static let discoveryURL = "https://gapp-api.gwmapp-h.com/gcar/v1/app/android/vehicle/query-vehicle-list"
    static let autoAiLoginURL = "https://gapp-api.gwmapp-h.com/tsp/v1/proxy/navinfo/GW.M.APP_LOGIN"

    static let beanTechLoginPath = "/app-api/api/v1.0/userAuth/loginSSOAccount"
    static let beanTechStatusPath = "/app-api/api/v3.0/vehicle/getLastStatus"
    static let beanTechSendPath = "/app-api/api/v1.0/vehicle/T5/sendCmd"
    static let beanTechTimelyPath = "/app-api/api/v3.0/vehicle/remote-ctrl/timely"
    static let beanTechResultPath = "/app-api/api/v1.0/vehicle/getRemoteCtrlResultT5"
    /// BeanTech 安防凭证换取接口（哈弗 H6 等车型的 T5/sendCmd 需要）
    static let beanTechTokenPath = "/app-api/api/v3.0/vehicle/security/generate-token"

    static let sourceAppVersion = "2.1.5"
    static let sourceAppCode = "2150"
    static let officialUserAgent = "okhttp/4.2.2"
    static let gAppAppId = "GWM-APP-ANDROID-1100018"
    static let noteId = "145765423214576567716671"

    var session: GWMSession
    private let urlSession: URLSession

    init(session: GWMSession, urlSession: URLSession = .shared) {
        self.session = session
        self.urlSession = urlSession
    }

    // MARK: - 登录链路

    /// 请求短信验证码（flag=LOGIN，body 走 G_A 加密信封）。
    func requestSMSCode(phone: String) async throws {
        session.phone = phone
        _ = try await gAppPost(
            operation: "request_verification",
            url: Self.smsRequestURL,
            body: [("phone", .string(phone)), ("flag", .string("LOGIN"))],
            encrypted: true
        )
    }

    /// 短信验证码登录（G-App → BeanTech SSO → AutoAI 三段式），成功后返回车辆列表。
    func loginSMS(phone: String, code: String) async throws -> [Vehicle] {
        session.phone = phone
        let data = try await gAppPost(
            operation: "login",
            url: Self.smsLoginURL,
            body: [("code", .string(code)), ("phone", .string(phone)), ("deviceToken", .string(""))],
            encrypted: true
        )
        try applyGAppData(data)
        try await initializeServices()
        return try await fetchVehicles()
    }

    /// gToken 刷新 + 重新初始化下游两个短命会话。
    func refresh() async throws {
        guard session.hasGApp, let gt = session.gToken, let gr = session.gRefreshToken else {
            throw GWMError.auth("没有可刷新的登录状态，请重新短信登录")
        }
        let data = try await gAppPost(
            operation: "refresh_token",
            url: Self.refreshURL,
            body: [("token", .string(gt)), ("refreshToken", .string(gr))],
            encrypted: true
        )
        try applyGAppData(data)
        try await initializeServices()
    }

    /// 会话失效（-101 / 认证失败）时按代价从低到高恢复：重初始化短命会话 → refreshToken。
    func recoverSession() async throws {
        do {
            try await initializeServices()
            return
        } catch {
            // 短命会话重初始化失败，继续尝试 refreshToken 刷新
        }
        try await refresh()
    }

    /// BeanTech SSO 登录 + AutoAI 登录。
    func initializeServices() async throws {
        guard let sso = (session.ssoToken?.isEmpty == false ? session.ssoToken : session.ptToken), !sso.isEmpty else {
            throw GWMError.schema("缺少 ssoToken，无法登录 BeanTech")
        }

        // ---- BeanTech SSO ----
        let body = DotNetJSON.encode(.object([
            ("appType", .int(0)),
            ("deviceId", .string(session.deviceId)),
            ("phone", .string(session.phone ?? "")),
            ("ssoId", .string(session.userId ?? "")),
            ("ssoToken", .string(sso)),
        ]))
        let timestamp = String(msNow())
        let nonce = randomNonce()
        var headers = beanTechBaseHeaders(nonce: nonce, timestamp: timestamp)
        headers["bt-auth-sign"] = GWSign.beanTechSign(
            method: "POST",
            path: Self.beanTechLoginPath,
            nonce: nonce,
            timestamp: timestamp,
            parameter: "json=" + body
        )
        if let bid = session.beanId, !bid.isEmpty {
            headers["beanId"] = bid
        }
        headers["Content-Type"] = "application/json; charset=UTF-8"
        var request = URLRequest(url: URL(string: Self.beanTechBase + Self.beanTechLoginPath)!)
        request.httpMethod = "POST"
        request.httpBody = Data(body.utf8)
        for (k, v) in headers { request.setValue(v, forHTTPHeaderField: k) }
        let (btData, _) = try await perform(request, operation: "initialize_bean_tech")
        let btRoot = try decodeGAppResponse(btData, operation: "initialize_bean_tech")
        guard let btDict = btRoot as? [String: Any] else {
            throw GWMError.schema("BeanTech 登录响应格式异常")
        }
        guard let accessToken = Parse.stringValue(Parse.ciGet(btDict, "accessToken")), !accessToken.isEmpty else {
            throw GWMError.schema("BeanTech 登录响应缺少 accessToken")
        }
        session.btAccessToken = accessToken
        if let refreshToken = Parse.stringValue(Parse.ciGet(btDict, "refreshToken")), !refreshToken.isEmpty {
            session.btRefreshToken = refreshToken
        }
        if let btBeanId = Parse.stringValue(Parse.ciGet(btDict, "beanId")), !btBeanId.isEmpty {
            session.btBeanId = btBeanId
        } else {
            session.btBeanId = session.beanId
        }

        // ---- AutoAI ----
        guard let ssoToken = session.ssoToken, !ssoToken.isEmpty else {
            throw GWMError.schema("缺少 ssoToken，无法登录 AutoAI")
        }
        let tsMs = String(msNow())
        let wrapper = buildAutoAIWrapper(
            fn: "GW.M.APP_LOGIN",
            body: [
                ("appType", .int(0)),
                ("phone", .string(session.phone ?? "")),
                ("pushId", .string("0")),
                ("pushKey", .string("0")),
                ("ssoid", .string(session.userId ?? "")),
                ("ssoTk", .string(ssoToken)),
            ],
            tk: ""
        )
        let urlString = Self.autoAiLoginURL + "?p=" + percentEncodeRFC3986(DotNetJSON.encode(wrapper))
        guard let url = URL(string: urlString) else {
            throw GWMError.schema("AutoAI 登录 URL 构造失败")
        }
        var request2 = URLRequest(url: url)
        request2.httpMethod = "GET"
        let autoHeaders: [String: String] = [
            "v": "1.0",
            "cid": session.deviceId,
            "client": "phone",
            "sign": GWSign.autoAiSign(timestamp: tsMs),
            "time": tsMs,
            "ckey": GWSign.autoAiCkey,
            "protocolVer": "2.1.2",
            "brandType": "GWM",
            "User-Agent": Self.officialUserAgent,
        ]
        for (k, v) in autoHeaders { request2.setValue(v, forHTTPHeaderField: k) }
        let (autoData, _) = try await perform(request2, operation: "initialize_auto_ai")
        let autoRoot = try decodeAutoAIResponse(autoData, operation: "initialize_auto_ai")
        guard let tokenId = Parse.stringValue(Parse.ciGet(autoRoot, "tokenId")), !tokenId.isEmpty,
              let autoUserId = Parse.stringValue(Parse.ciGet(autoRoot, "userId")), !autoUserId.isEmpty else {
            throw GWMError.schema("AutoAI 登录响应缺少 tokenId/userId")
        }
        session.autoTokenId = tokenId
        session.autoUserId = autoUserId
    }

    // MARK: - 车辆列表

    func fetchVehicles() async throws -> [Vehicle] {
        let data = try await gAppPost(
            operation: "acquire_vehicles",
            url: Self.discoveryURL,
            body: [("vehicleVersion", .int(13))],
            encrypted: false
        )
        let value = Parse.ciGet(data, "acquireVehiclesList") ?? data
        guard let list = value as? [Any] else {
            throw GWMError.schema("车辆列表格式异常")
        }
        var vehicles: [Vehicle] = []
        for item in list {
            guard let dict = item as? [String: Any],
                  let vin = Parse.stringValue(Parse.ciGet(dict, "vin")),
                  !vin.isEmpty else { continue }
            let platform = (Parse.stringValue(Parse.ciGet(dict, "belongPlatform")) ?? "").trimmingCharacters(in: .whitespaces)
            vehicles.append(Vehicle(
                vin: vin.uppercased(),
                modelName: Parse.stringValue(Parse.ciGet(dict, "modelName")),
                seriesName: Parse.stringValue(Parse.ciGet(dict, "appShowSeriesName")),
                nickname: Parse.stringValue(Parse.ciGet(dict, "vehicleNick")),
                brandName: Parse.stringValue(Parse.ciGet(dict, "brandName")),
                platform: platform
            ))
        }
        return vehicles
    }

    // MARK: - 车况

    /// 车况查询（v3.0 getLastStatus，BeanTech 签名）。返回 key 已全部小写的原始字典。
    func fetchStatus(vin: String) async throws -> [String: Any] {
        guard session.loggedIn else { throw GWMError.auth("未完成登录") }
        let v = vin.uppercased()
        let timestamp = String(msNow())
        let nonce = randomNonce()
        let headers = try beanTechHeaders(
            method: "GET",
            path: Self.beanTechStatusPath,
            nonce: nonce,
            timestamp: timestamp,
            parameter: "vin=" + v,
            vin: v
        )
        guard let url = URL(string: Self.beanTechBase + Self.beanTechStatusPath + "?vin=" + v) else {
            throw GWMError.schema("车况 URL 构造失败")
        }
        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        for (k, val) in headers { request.setValue(val, forHTTPHeaderField: k) }
        let (data, _) = try await perform(request, operation: "get_last_status")
        let decoded = try decodeGAppResponse(data, operation: "get_last_status")
        return Parse.lowercasedDict(decoded)
    }

    // MARK: - 远控

    /// 发送远控命令，返回命令标识（BeanTech 的 seqNo 或 AutoAI 的 transactionId）。
    /// 遇到会话失效自动恢复并重试一次。
    func sendCommand(vin: String, spec: CommandSpec, platform: String) async throws -> String {
        do {
            return try await sendCommandInner(vin: vin, spec: spec, platform: platform)
        } catch let e as GWMError {
            if case .auth(let msg) = e,
               msg.contains("会话") || msg.contains("-101") || msg.contains("认证失败") {
                try await recoverSession()
                return try await sendCommandInner(vin: vin, spec: spec, platform: platform)
            }
            throw e
        }
    }

    private func sendCommandInner(vin: String, spec: CommandSpec, platform: String) async throws -> String {
        let v = vin.uppercased()
        guard session.loggedIn else { throw GWMError.auth("未完成登录") }
        let plat = platform.trimmingCharacters(in: .whitespaces).lowercased()
        if plat == "beantech" {
            return try await sendBeanTechCommand(vin: v, spec: spec)
        }
        guard let cmdCode = AutoAICodes.map[spec.controlType] else {
            throw GWMError.auth("平台 \(plat.isEmpty ? "未知" : plat) 暂不支持「\(spec.title)」")
        }
        let function = spec.controlType == "ENGINE_START" ? "GW.M.SET_AND_OPEN_COMMAND" : "GW.M.SEND_COMMON_COMMAND"
        var extra: [(String, JValue)]?
        if spec.controlType == "ENGINE_START" {
            // 远程启动必须带 engineParams.runTime（分钟），缺字段 AutoAI 报 -106
            var minutes = 15
            if let body = spec.cmdBody,
               let item = body.first(where: { $0.0 == "operationTime" }),
               case .int(let seconds) = item.1 {
                minutes = max(1, seconds / 60)
            }
            extra = [("engineParams", .object([("runTime", .int(minutes))]))]
        }
        return try await sendAutoAICommand(vin: v, cmdCode: cmdCode, function: function, extra: extra)
    }

    /// BeanTech 平台：T5/sendCmd（或鸣笛/闪灯走 remote-ctrl/timely 即时通道）。
    ///
    /// 哈弗 H6 等部分 BeanTech 车型对 T5/sendCmd 要求安全凭证：必须先用「车控凭证(securityPwd)」
    /// 调 security/generate-token 换取 securityToken，再带 `securityToken` 头走 remote-ctrl/timely，
    /// 否则云端返回 550002「操作类型不能为空」。未配置凭证时退回旧的 T5/sendCmd（坦克 300 等可用）。
    private func sendBeanTechCommand(vin: String, spec: CommandSpec) async throws -> String {
        let timely = AutoAICodes.timelyControlTypes.contains(spec.controlType)
        if !timely, let credential = SessionStore.loadBeanTechCredential(), !credential.isEmpty {
            return try await sendBeanTechAuthorizedCommand(vin: vin, spec: spec, credential: credential)
        }
        let seqNo = randomSequence()
        var entry: [(String, JValue)] = [("controlType", .string(spec.controlType))]
        if !timely {
            entry.append(("cmdBody", spec.cmdBody.map { JValue.object($0) } ?? .null))
        }
        var payload: [(String, JValue)] = [
            ("vin", .string(vin)),
            ("seqNo", .string(seqNo)),
            ("sendType", .int(0)),
            ("commands", .array([.object(entry)])),
        ]
        if !timely {
            payload.append(("isSaveConfig", .null))
        }
        let body = DotNetJSON.encode(.object(payload))
        let path = timely ? Self.beanTechTimelyPath : Self.beanTechSendPath
        let timestamp = String(msNow())
        let nonce = randomNonce()
        var headers = try beanTechHeaders(
            method: "POST",
            path: path,
            nonce: nonce,
            timestamp: timestamp,
            parameter: "json=" + body,
            vin: vin
        )
        headers["Content-Type"] = "application/json; charset=UTF-8"
        guard let url = URL(string: Self.beanTechBase + path) else {
            throw GWMError.schema("远控 URL 构造失败")
        }
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.httpBody = Data(body.utf8)
        for (k, val) in headers { request.setValue(val, forHTTPHeaderField: k) }
        let (data, _) = try await perform(request, operation: "send_cmd")
        _ = try decodeGAppResponse(data, operation: "send_cmd")
        return seqNo
    }

    // MARK: - BeanTech 安全凭证通道（哈弗 H6 等）

    /// generate-token 的请求体：`{"eventType":2,"securityPwd":"<凭证>","version":1}`。
    static func beanTechTokenBody(credential: String) -> String {
        DotNetJSON.encode(.object([
            ("eventType", .int(2)),
            ("securityPwd", .string(credential)),
            ("version", .int(1)),
        ]))
    }

    /// 已授权命令的请求体：不含 isSaveConfig；cmdBody 为空时整体省略。
    static func beanTechAuthorizedPayload(vin: String, seqNo: String, spec: CommandSpec) -> String {
        var entry: [(String, JValue)] = [("controlType", .string(spec.controlType))]
        if let cmdBody = spec.cmdBody {
            entry.append(("cmdBody", .object(cmdBody)))
        }
        return DotNetJSON.encode(.object([
            ("vin", .string(vin)),
            ("seqNo", .string(seqNo)),
            ("sendType", .int(0)),
            ("commands", .array([.object(entry)])),
        ]))
    }

    /// 用安防凭证换取一次性 securityToken（BeanTech 签名，data 为裸 token，不做 G_A 解密）。
    private func authorizeBeanTech(vin: String, credential: String) async throws -> String {
        let body = Self.beanTechTokenBody(credential: credential)
        let timestamp = String(msNow())
        let nonce = randomNonce()
        var headers = try beanTechHeaders(
            method: "POST",
            path: Self.beanTechTokenPath,
            nonce: nonce,
            timestamp: timestamp,
            parameter: "json=" + body,
            vin: vin
        )
        headers["Content-Type"] = "application/json; charset=UTF-8"
        guard let url = URL(string: Self.beanTechBase + Self.beanTechTokenPath) else {
            throw GWMError.schema("凭证 URL 构造失败")
        }
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.httpBody = Data(body.utf8)
        for (k, val) in headers { request.setValue(val, forHTTPHeaderField: k) }
        let (data, _) = try await perform(request, operation: "authorize_bean_tech")
        guard let root = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw GWMError.schema("authorize_bean_tech: 响应不是 JSON 对象")
        }
        let code = Parse.stringValue(Parse.ciGet(root, "code")) ?? ""
        if !code.isEmpty && !["0", "000000", "200"].contains(code) {
            if code == "550002" {
                throw GWMError.auth("车控凭证无效或已过期（550002），请核对 6 位车控密码后重新生成凭证")
            }
            if code == "551101" {
                throw GWMError.auth("车控凭证格式被云端拒绝(551101)：请确认填的是 encode_pin.py 输出的 64 位编码凭证（不是 6 位车控密码），重新生成后再保存")
            }
            let desc = Parse.stringValue(Parse.ciGet(root, "description")) ?? Parse.stringValue(Parse.ciGet(root, "msg")) ?? ""
            throw GWMError.auth("authorize_bean_tech: API 返回错误码 \(code) \(desc)")
        }
        guard let token = Parse.ciGet(root, "data") as? String, !token.isEmpty else {
            throw GWMError.schema("authorize_bean_tech: 响应缺少 securityToken")
        }
        return token
    }

    /// 带 securityToken 的 v3 timely 命令（不落 T5/sendCmd）。
    private func sendBeanTechAuthorizedCommand(vin: String, spec: CommandSpec, credential: String) async throws -> String {
        let seqNo = randomSequence()
        let token = try await authorizeBeanTech(vin: vin, credential: credential)
        let body = Self.beanTechAuthorizedPayload(vin: vin, seqNo: seqNo, spec: spec)
        let path = Self.beanTechTimelyPath
        let timestamp = String(msNow())
        let nonce = randomNonce()
        var headers = try beanTechHeaders(
            method: "POST",
            path: path,
            nonce: nonce,
            timestamp: timestamp,
            parameter: "json=" + body,
            vin: vin
        )
        headers["Content-Type"] = "application/json; charset=UTF-8"
        headers["securityToken"] = token
        guard let url = URL(string: Self.beanTechBase + path) else {
            throw GWMError.schema("远控 URL 构造失败")
        }
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.httpBody = Data(body.utf8)
        for (k, val) in headers { request.setValue(val, forHTTPHeaderField: k) }
        let (data, _) = try await perform(request, operation: "send_cmd")
        _ = try decodeGAppResponse(data, operation: "send_cmd")
        return seqNo
    }

    /// AutoAI 通用指令通道（navinfo / gtsp / 未知平台），走 ti.gwm.com.cn:8443/tsp/ead。
    private func sendAutoAICommand(vin: String, cmdCode: Int, function: String, extra: [(String, JValue)]?) async throws -> String {
        let tsMs = String(msNow())
        var body: [(String, JValue)] = [
            ("flag", .int(1)),
            ("signStr", .string(GWCrypto.md5Hex(vin + (session.autoTokenId ?? "")))),
            ("userId", .string(session.autoUserId ?? "")),
            ("userType", .string("0")),
            ("vin", .string(vin)),
            ("cmdCode", .int(cmdCode)),
        ]
        if let extra = extra {
            body.append(contentsOf: extra)
        }
        let wrapper = buildAutoAIWrapper(fn: function, body: body, tk: session.autoTokenId ?? "")
        let urlString = Self.autoAiDirect + "?p=" + percentEncodeRFC3986(DotNetJSON.encode(wrapper))
        guard let url = URL(string: urlString) else {
            throw GWMError.schema("AutoAI 远控 URL 构造失败")
        }
        let headers: [String: String] = [
            "v": "1.0",
            "cid": session.deviceId,
            "client": "phone",
            "sign": GWSign.autoAiSign(timestamp: tsMs),
            "time": tsMs,
            "ckey": GWSign.autoAiCkey,
            "protocolVer": "2.1.2",
            "token": session.autoTokenId ?? "",
            "brandType": "GWM",
            "User-Agent": Self.officialUserAgent,
        ]
        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        for (k, val) in headers { request.setValue(val, forHTTPHeaderField: k) }
        let (data, _) = try await perform(request, operation: "send_cmd")
        let result = try decodeAutoAIResponse(data, operation: "send_cmd")
        guard let transactionId = Parse.stringValue(Parse.ciGet(result, "transactionId")) else {
            throw GWMError.schema("AutoAI 远控响应缺少 transactionId")
        }
        return transactionId
    }

    /// 查询 BeanTech 远控执行结果（getRemoteCtrlResultT5）。
    func getCommandResult(vin: String, seqNo: String) async throws -> Any {
        guard session.loggedIn else { throw GWMError.auth("未完成登录") }
        let v = vin.uppercased()
        let timestamp = String(msNow())
        let nonce = randomNonce()
        let headers = try beanTechHeaders(
            method: "GET",
            path: Self.beanTechResultPath,
            nonce: nonce,
            timestamp: timestamp,
            parameter: "seqno=" + seqNo,
            vin: v
        )
        guard let url = URL(string: Self.beanTechBase + Self.beanTechResultPath + "?seqNo=" + percentEncodeRFC3986(seqNo)) else {
            throw GWMError.schema("结果查询 URL 构造失败")
        }
        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        for (k, val) in headers { request.setValue(val, forHTTPHeaderField: k) }
        let (data, _) = try await perform(request, operation: "get_cmd_result")
        return try decodeGAppResponse(data, operation: "get_cmd_result")
    }

    // MARK: - G-App 请求

    private func gAppPost(operation: String, url: String, body: [(String, JValue)], encrypted: Bool) async throws -> Any {
        let logicalJSON = DotNetJSON.encode(.object(body))
        let rawBody: String
        if encrypted {
            rawBody = try GWCrypto.encryptGA(logicalJSON)
        } else {
            rawBody = logicalJSON
        }
        let timestamp = String(msNow() / 1000 * 1000)

        let signingHeaders: [String: String] = [
            "Authorization": session.btAccessToken ?? "",
            "SourceApp": "GWM",
            "SourceType": "ANDROID",
            "SourceAppVer": Self.sourceAppVersion,
            "Timestamp": timestamp,
            "DeviceId": session.deviceId,
            "AppId": Self.gAppAppId,
            "NoteId": Self.noteId,
        ]
        var headers: [String: String] = [:]
        if let g = session.gToken, !g.isEmpty { headers["G-TOKEN"] = g }
        headers["Authorization"] = session.btAccessToken ?? ""
        if let uid = session.userId, !uid.isEmpty { headers["ssoId"] = uid }
        headers["SourceApp"] = "GWM"
        headers["SourceType"] = "ANDROID"
        headers["SourceAppVer"] = Self.sourceAppVersion
        headers["SourceAppCode"] = Self.sourceAppCode
        headers["Timestamp"] = timestamp
        headers["DeviceId"] = session.deviceId
        headers["AppId"] = Self.gAppAppId
        if let bid = session.beanId, !bid.isEmpty { headers["beanId"] = bid }
        headers["NoteId"] = Self.noteId
        headers["Sign"] = GWSign.defaultSign(method: "POST", url: url, rawBody: rawBody, headers: signingHeaders)
        headers["User-Agent"] = Self.officialUserAgent
        headers["Content-Type"] = "application/json; charset=UTF-8"

        guard let nsURL = URL(string: url) else {
            throw GWMError.schema("\(operation): URL 无效")
        }
        var request = URLRequest(url: nsURL)
        request.httpMethod = "POST"
        request.httpBody = Data(rawBody.utf8)
        for (k, v) in headers { request.setValue(v, forHTTPHeaderField: k) }
        let (data, _) = try await perform(request, operation: operation)
        return try decodeGAppResponse(data, operation: operation)
    }

    // MARK: - 请求头

    private func beanTechBaseHeaders(nonce: String, timestamp: String) -> [String: String] {
        [
            "bt-auth-appkey": GWSign.beanTechAppKey,
            "bt-auth-nonce": nonce,
            "bt-auth-timestamp": timestamp,
            "rs": "2",
            "appId": "097a7099af30d960",
            "brand": "10",
            "terminal": "GW_APP_GWM",
            "enterPriseId": "CC01",
            "cVer": Self.sourceAppVersion,
            "tenantId": "1",
            "operatorRole": "0",
            "User-Agent": Self.officialUserAgent,
        ]
    }

    private func beanTechHeaders(method: String, path: String, nonce: String, timestamp: String, parameter: String, vin: String) throws -> [String: String] {
        let beanId = session.btBeanId ?? session.beanId
        guard let access = session.btAccessToken, !access.isEmpty,
              let bid = beanId, !bid.isEmpty,
              let tokenId = session.autoTokenId, !tokenId.isEmpty else {
            throw GWMError.auth("BeanTech 会话不完整，请重新登录")
        }
        var headers = beanTechBaseHeaders(nonce: nonce, timestamp: timestamp)
        headers["bt-auth-sign"] = GWSign.beanTechSign(method: method, path: path, nonce: nonce, timestamp: timestamp, parameter: parameter)
        headers["accessToken"] = access
        headers["beanId"] = bid
        headers["vin"] = vin
        headers["tokenId"] = tokenId
        return headers
    }

    private func buildAutoAIWrapper(fn: String, body: [(String, JValue)], tk: String) -> JValue {
        let header: [(String, JValue)] = [
            ("brandType", .string("gwm")),
            ("cVer", .string(Self.sourceAppVersion)),
            ("fn", .string(fn)),
            ("fv", .string("0202")),
            ("mobileId", .string(session.deviceId)),
            ("osType", .string("Android")),
            ("osVer", .string("")),
            ("rs", .string("2")),
            ("ts", .string(chinaTimestamp())),
            ("tk", .string(tk)),
            ("v", .string("1.0")),
        ]
        return .object([("body", .object(body)), ("header", .object(header))])
    }

    // MARK: - HTTP 与响应解包

    private func perform(_ request: URLRequest, operation: String) async throws -> (Data, HTTPURLResponse) {
        do {
            let (data, response) = try await urlSession.data(for: request)
            guard let http = response as? HTTPURLResponse else {
                throw GWMError.network("\(operation): 响应无效")
            }
            if http.statusCode == 401 || http.statusCode == 403 {
                throw GWMError.auth("\(operation): 认证失败(HTTP \(http.statusCode))")
            }
            if !(200...299).contains(http.statusCode) {
                throw GWMError.network("\(operation): HTTP \(http.statusCode)")
            }
            return (data, http)
        } catch let e as GWMError {
            throw e
        } catch {
            throw GWMError.network("\(operation): \(error.localizedDescription)")
        }
    }

    private func decodeGAppResponse(_ data: Data, operation: String) throws -> Any {
        let root: Any
        do {
            root = try JSONSerialization.jsonObject(with: data)
        } catch {
            throw GWMError.schema("\(operation): 响应不是 JSON")
        }
        let code = Parse.stringValue(Parse.ciGet(root, "code")) ?? ""
        if !code.isEmpty && !["0", "000000", "200"].contains(code) {
            if code == "1013" {
                throw GWMError.riskControl("触发风控(1013)，请先在官方 APP 完成验证后再试")
            }
            if code == "550002" {
                throw GWMError.auth("车辆要求车控凭证(550002)：请到「设置 → 车控凭证」粘贴由 6 位车控密码生成的凭证后再试")
            }
            let desc = Parse.stringValue(Parse.ciGet(root, "message"))
                ?? Parse.stringValue(Parse.ciGet(root, "description"))
                ?? Parse.stringValue(Parse.ciGet(root, "msg"))
                ?? ""
            // 7000000 = 验证码已失效（短信登录最常见）；给出直接可操作的提示
            if code == "7000000" {
                throw GWMError.auth("短信验证码已失效，请点「获取验证码」重新发送，只输入最新一条短信里的 6 位数字")
            }
            if desc.isEmpty {
                throw GWMError.auth("\(operation): API 返回错误码 \(code)")
            }
            throw GWMError.auth("\(operation): \(desc)（错误码 \(code)）")
        }
        var dataValue = Parse.ciGet(root, "data")
        if dataValue == nil || dataValue is NSNull {
            dataValue = root
        }
        if let s = dataValue as? String, s.hasPrefix("G_A(") {
            let plain = try GWCrypto.decryptGA(s)
            guard let plainData = plain.data(using: .utf8),
                  let decoded = try? JSONSerialization.jsonObject(with: plainData) else {
                throw GWMError.schema("\(operation): G_A 信封解密失败")
            }
            dataValue = decoded
        }
        return dataValue ?? root
    }

    private func decodeAutoAIResponse(_ data: Data, operation: String) throws -> Any {
        let root: Any
        do {
            root = try JSONSerialization.jsonObject(with: data)
        } catch {
            throw GWMError.schema("\(operation): 响应不是 JSON")
        }
        guard let dict = root as? [String: Any], Parse.ciGet(dict, "header") != nil else {
            // 无 header → 按 G-App/BeanTech 信封解
            return try decodeGAppResponse(data, operation: operation)
        }
        let header = Parse.ciGet(dict, "header")
        let code = Parse.stringValue(Parse.ciGet(header, "c")) ?? ""
        if !code.isEmpty && code != "0" {
            if code == "1013" {
                throw GWMError.riskControl("触发风控(1013)，请先在官方 APP 完成验证后再试")
            }
            let msg = Parse.stringValue(Parse.ciGet(header, "m")) ?? ""
            if code == "-114" {
                throw GWMError.auth("\(operation): 上一条远控还在执行中(-114 \(msg))，请稍候再试")
            }
            throw GWMError.auth("\(operation): AutoAI 返回错误码 \(code) \(msg)")
        }
        if let body = Parse.ciGet(dict, "body"), !(body is NSNull) {
            return body
        }
        return dict
    }

    private func applyGAppData(_ data: Any) throws {
        guard let dict = data as? [String: Any] else {
            throw GWMError.schema("G-App 响应格式异常")
        }
        let gToken = Parse.stringValue(Parse.ciGet(dict, "gToken")) ?? Parse.stringValue(Parse.ciGet(dict, "token"))
        let gRefresh = Parse.stringValue(Parse.ciGet(dict, "gRefreshToken")) ?? Parse.stringValue(Parse.ciGet(dict, "refreshToken"))
        let userId = Parse.stringValue(Parse.ciGet(dict, "userId"))
        if let gt = gToken, !gt.isEmpty, let gr = gRefresh, !gr.isEmpty, let uid = userId, !uid.isEmpty {
            session.gToken = gt
            session.gRefreshToken = gr
            session.userId = uid
        }
        if let sso = Parse.stringValue(Parse.ciGet(dict, "ssoToken")), !sso.isEmpty { session.ssoToken = sso }
        if let pt = Parse.stringValue(Parse.ciGet(dict, "ptToken")), !pt.isEmpty { session.ptToken = pt }
        if let bean = Parse.stringValue(Parse.ciGet(dict, "beanId")), !bean.isEmpty { session.beanId = bean }
        if !session.hasGApp {
            throw GWMError.schema("G-App 登录响应缺少必需字段(gToken/gRefreshToken/userId)")
        }
    }

    // MARK: - 时间与随机

    private func msNow() -> Int {
        Int(Date().timeIntervalSince1970 * 1000)
    }

    /// AutoAI 本地时间戳：yyyyMMddHHmmssfff（UTC+8）
    private func chinaTimestamp() -> String {
        let now = Date()
        let ms = Int(now.timeIntervalSince1970 * 1000) % 1000
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 8 * 3600) ?? .current
        let c = calendar.dateComponents([.year, .month, .day, .hour, .minute, .second], from: now)
        return String(
            format: "%04d%02d%02d%02d%02d%02d%03d",
            c.year ?? 0, c.month ?? 0, c.day ?? 0, c.hour ?? 0, c.minute ?? 0, c.second ?? 0, ms
        )
    }

    /// BeanTech nonce：16 位小写十六进制
    private func randomNonce() -> String {
        GWCrypto.randomHex(8)
    }

    /// BeanTech seqNo：32 位十六进制 + 4 位数字
    private func randomSequence() -> String {
        GWCrypto.randomHex(16) + String(Int.random(in: 1000...9999))
    }
}
