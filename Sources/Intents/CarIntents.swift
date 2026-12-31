import Foundation
import AppIntents

/// 快捷指令 / Siri 可用的远控动作
enum QuickCommand {
    case lock
    case unlock
    case horn
    case flash
    case engineStart
    case engineStop
    case acOn
    case acOff
}

enum QuickActionRunner {
    static func spec(for command: QuickCommand) -> CommandSpec {
        switch command {
        case .lock:
            return CarCommands.lock()
        case .unlock:
            return CarCommands.unlock()
        case .horn:
            return CarCommands.whistle()
        case .flash:
            return CarCommands.flash()
        case .engineStart:
            return CarCommands.engineStart()
        case .engineStop:
            return CarCommands.engineStop()
        case .acOn:
            let temp = (UserDefaults.standard.object(forKey: SessionStore.acTempKey) as? Int) ?? 24
            return CarCommands.acStart(temp: temp)
        case .acOff:
            return CarCommands.acStop()
        }
    }

    /// 在 App 进程内用 Keychain 中的会话执行一条远控（供 Siri / 快捷指令 / 控制中心调用）。
    static func run(_ command: QuickCommand) async throws {
        guard let stored = SessionStore.loadSession(), stored.loggedIn else {
            throw GWMError.auth("尚未登录，请先打开 App 完成手机号登录")
        }
        guard let vin = UserDefaults.standard.string(forKey: SessionStore.selectedVinKey), !vin.isEmpty else {
            throw GWMError.auth("尚未选择车辆，请先打开 App")
        }
        let vehicle = SessionStore.loadVehicles().first(where: { $0.vin == vin })
        let platformRaw = vehicle?.platform ?? ""
        let plat = GWPlatform(raw: platformRaw)

        var action = spec(for: command)
        // 非 BeanTech 平台的空调映射为远程启动 / 熄火
        if command == .acOn && plat.mapsACToEngine {
            action = CarCommands.engineStart()
        }
        if command == .acOff && plat.mapsACToEngine {
            action = CarCommands.engineStop()
        }

        let client = GWMClient(session: stored)
        _ = try await client.sendCommand(vin: vin, spec: action, platform: platformRaw)
        // 保存可能被恢复 / 刷新的会话
        SessionStore.saveSession(client.session)
    }
}

// MARK: - App Intents

struct LockCarIntent: AppIntent {
    static var title: LocalizedStringResource = "远程锁车"

    func perform() async throws -> some IntentResult & ProvidesDialog {
        try await QuickActionRunner.run(.lock)
        return .result(dialog: "锁车指令已发送")
    }
}

struct UnlockCarIntent: AppIntent {
    static var title: LocalizedStringResource = "远程解锁"

    func perform() async throws -> some IntentResult & ProvidesDialog {
        try await QuickActionRunner.run(.unlock)
        return .result(dialog: "解锁指令已发送")
    }
}

struct HornCarIntent: AppIntent {
    static var title: LocalizedStringResource = "鸣笛找车"

    func perform() async throws -> some IntentResult & ProvidesDialog {
        try await QuickActionRunner.run(.horn)
        return .result(dialog: "已发送鸣笛指令")
    }
}

struct FlashCarIntent: AppIntent {
    static var title: LocalizedStringResource = "闪灯找车"

    func perform() async throws -> some IntentResult & ProvidesDialog {
        try await QuickActionRunner.run(.flash)
        return .result(dialog: "已发送闪灯指令")
    }
}

struct EngineStartCarIntent: AppIntent {
    static var title: LocalizedStringResource = "远程启动发动机"

    func perform() async throws -> some IntentResult & ProvidesDialog {
        try await QuickActionRunner.run(.engineStart)
        return .result(dialog: "远程启动指令已发送")
    }
}

struct EngineStopCarIntent: AppIntent {
    static var title: LocalizedStringResource = "远程熄火"

    func perform() async throws -> some IntentResult & ProvidesDialog {
        try await QuickActionRunner.run(.engineStop)
        return .result(dialog: "远程熄火指令已发送")
    }
}

struct ACOnCarIntent: AppIntent {
    static var title: LocalizedStringResource = "开启远程空调"

    func perform() async throws -> some IntentResult & ProvidesDialog {
        try await QuickActionRunner.run(.acOn)
        return .result(dialog: "空调开启指令已发送")
    }
}

struct ACOffCarIntent: AppIntent {
    static var title: LocalizedStringResource = "关闭远程空调"

    func perform() async throws -> some IntentResult & ProvidesDialog {
        try await QuickActionRunner.run(.acOff)
        return .result(dialog: "空调关闭指令已发送")
    }
}

struct GWMKeyShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: LockCarIntent(),
            phrases: ["用\(.applicationName)锁车", "\(.applicationName)锁车"],
            shortTitle: "锁车",
            systemImageName: "lock.fill"
        )
        AppShortcut(
            intent: UnlockCarIntent(),
            phrases: ["用\(.applicationName)解锁车辆"],
            shortTitle: "解锁",
            systemImageName: "lock.open.fill"
        )
        AppShortcut(
            intent: ACOnCarIntent(),
            phrases: ["用\(.applicationName)开启空调"],
            shortTitle: "开空调",
            systemImageName: "snowflake"
        )
        AppShortcut(
            intent: ACOffCarIntent(),
            phrases: ["用\(.applicationName)关闭空调"],
            shortTitle: "关空调",
            systemImageName: "xmark"
        )
        AppShortcut(
            intent: EngineStartCarIntent(),
            phrases: ["用\(.applicationName)远程启动"],
            shortTitle: "远程启动",
            systemImageName: "power"
        )
        AppShortcut(
            intent: EngineStopCarIntent(),
            phrases: ["用\(.applicationName)远程熄火"],
            shortTitle: "远程熄火",
            systemImageName: "stop.fill"
        )
    }
}
