# GWM 钥匙（GWMKey）

非官方 iOS 客户端：用 iPhone 远程控制**长城 / 哈弗中国区**车辆（哈弗 H6 三代、大狗、枭龙、坦克、长城炮、魏牌等，凡「长城汽车」/「哈弗智家」APP 可远程控车的车型均适用，实际可用指令取决于车辆归属平台）。

协议**不是**逆向官方 APP 得到的，而是移植自两个开源项目已实测的实现：

- [chaosl1996/gwm_cn_ha](https://github.com/chaosl1996/gwm_cn_ha)：中国云短信登录、token 刷新、车况解析、车控指令参数（协议参考文本见 `docs/reference_*.py.txt`）
- [moryoav/ha-gwm-ev](https://github.com/moryoav/ha-gwm-ev)：其逆向的签名 / 登录 / 远控通道结论

> 仅用于控制**本人车辆**。云端接口由长城控制，随时可能变更；使用风险自负，远控请仅在停车、安全环境下操作，车辆实际状态以官方 APP 为准。

## 功能

- **短信登录**：手机号 + 验证码，三段式会话（G-App → BeanTech SSO → AutoAI）自动完成，token 过期自动用 refreshToken 续期，**无需抓包**
- **车况**：车锁 / 引擎 / 空调 / 门 / 窗 / 天窗 / 后备箱 / 引擎盖、油量、油表格数、续航、里程、车厢温度、胎压 + 胎温（四轮）、PHEV 电量 / 纯电续航、平均油耗、灯光、防盗 / 油量低 / 胎压报警；下拉刷新 + 60 秒自动轮询 + 本地缓存
- **远控**（按平台路由，与 HA 集成一致）：
  - 门锁：锁车 / 解锁
  - 找车：鸣笛 / 闪灯 / 鸣笛+闪灯（即时通道）
  - 车窗：关闭全车窗 / 关闭天窗
  - 发动机：远程启动（15 分钟）/ 远程熄火
  - 远程空调：17~31℃ 调温 + 开 / 关（仅 BeanTech 平台有独立空调指令；gtsp 平台自动映射为远程启动 / 熄火）
  - 冬季 / 舒适包：前 / 后除霜、方向盘加热、主 / 副驾座椅加热 / 通风（仅 BeanTech 平台）
- **Siri / 快捷指令 / 控制中心 / 轻点背面**：内置 App Intents（锁车、解锁、鸣笛、闪灯、远程启动、远程熄火、开 / 关空调），可在「快捷指令」APP 里配置到锁屏小组件、控制中心、Action Button、轻点背面或 Hey Siri
- 会话存本机 **Keychain**，车辆 / 缓存存 UserDefaults，不经过任何第三方服务器
- **界面与附加功能**：渐变主卡片（车锁 / 引擎 / 空调状态胶囊）、油量进度条、车况异常提醒条、车门 / 车窗 / 设备状态（灯光、除霜、方向盘加热等）分组展示、空调温度滑杆、发送中提示、最近 4 条远控操作记录、设置页「原始车况 JSON」查看与复制、多车快捷切换

## 目录结构

```
project.yml                  XcodeGen 工程描述
Sources/
  GWMKeyApp.swift            入口
  Core/
    DotNetJSON.swift         .NET 风格紧凑 JSON 编码（参与签名，需逐字节一致）
    GWCrypto.swift           SHA-256 / MD5 / HMAC-SHA1 / AES-256-CBC / G_A 信封
    GWSign.swift             G-App Sign、BeanTech bt-auth-sign、AutoAI sign 三种签名
    GWMClient.swift          三段式登录、刷新、车况、远控、结果查询
    SessionStore.swift       Keychain + UserDefaults 持久化
  Models/
    Models.swift             Vehicle / GWPlatform / VehicleStatus 解析
    Commands.swift           全部远控指令的参数工厂
  ViewModels/AppModel.swift  全局状态
  Views/                     登录、车库、车况、控制、设置界面（SwiftUI）
  Intents/CarIntents.swift   App Intents + AppShortcutsProvider（Siri / 快捷指令）
Tests/ProtocolTests.swift    协议移植校验（向量由原版 Python 生成）
docs/protocol-vectors.json   金标准测试向量（含预期值）
docs/reference_*.py.txt      参考协议源码（上游 gwm_cn_ha）
.github/workflows/ios-build.yml  CI：跑单测 + 构建未签名 IPA
```

## 构建

本工程用 [XcodeGen](https://github.com/yonaskolb/XcodeGen) 生成 `.xcodeproj`，仓库不提交 pbxproj。

### 方式一：GitHub Actions（推荐，Windows 也能用）

1. 在 GitHub 新建一个**私有**仓库，把本目录全部文件推上去（`git init && git add . && git commit -m init && git push`）。
2. 打开仓库 **Actions** 页，等待 `build-ipa` 工作流跑完：
   - `test` job：跑 `ProtocolTests`，验证签名 / 加密 / JSON 编码 / 车况解析与 Python 原版逐字节一致。
   - `build` job：`xcodebuild` 未签名构建，打包 `GWMKey-unsigned.ipa`。
3. 从该次运行的 **Artifacts** 下载 `GWMKey-unsigned-ipa`（zip 解压得到 `GWMKey-unsigned.ipa`）。
4. 自签安装（任选）：轻松签 / 全能签 / 爱思助手 / Sideloadly / AltStore。用自己的 Apple ID 或证书签名即可；免费 Apple ID 签的 7 天过期，需重签。

### 方式二：Mac 本地

```bash
brew install xcodegen
xcodegen generate
open GWMKey.xcodeproj
```

在 Xcode 里选中 `GWMKey` target → Signing & Capabilities 选自己的 Team，必要时改 `PRODUCT_BUNDLE_IDENTIFIER`（`project.yml` 里改），连 iPhone 运行即可（真机需在 设置 → 通用 → VPN与设备管理 信任开发者）。

跑单测：`xcodebuild test -project GWMKey.xcodeproj -scheme GWMKey -destination 'platform=iOS Simulator,name=iPhone 16'`

## 使用

1. **准备专用小号**（重要，与上游集成一致的建议）：在官方 APP 里用另一个手机号注册/登录并接受车主授权，完成一次验证；本 App 不要和手机上的官方 APP 同时用同一个号，否则会互相顶号导致 token 失效。
2. 打开「GWM 钥匙」→ 输入手机号 → 获取验证码 → 输入短信验证码 → 登录并读取车辆 → 多辆车时选择车辆。
3. 首页即车况与全部控制按钮。带确认弹窗的指令（解锁 / 远程启动 / 熄火 / 开空调）需二次确认。
4. 指令经云端转发，发出后车辆执行约 10~30 秒（深度休眠更久），App 会在 7 秒后自动刷新一次车况，也可下拉手动刷新。
5. **Siri / 快捷指令**：打开「快捷指令」APP → 新建 → 搜索「GWM 钥匙」或「远程锁车」等动作，加入指令后挂到锁屏小组件 / 控制中心 / 轻点背面 / 喊 Siri。系统设置 → Siri 与搜索里也能看到「GWM 钥匙」提供的快捷指令建议。
6. 若提示「触发风控(1013)」：先去官方 APP 登录一次该小号完成验证，再回来重试。若提示会话失效（-101 / 认证失败）：App 会自动尝试恢复并重试一次，仍失败请退出重新短信登录。
7. **车控凭证（哈弗 H6 等 BeanTech 车型必填）**：若下发锁车 / 空调 / 启动等指令时提示 `550002 操作类型不能为空`（鸣笛、闪灯正常），说明车辆要求安全凭证。到官方 APP（哈弗智家）的安防设置里确认 6 位「车控密码 / 安防密码」，用 `ha-gwm-ev` 的 `bean_tech_lock` 编码器把它编码成 `securityPwd` 凭证（6 位 PIN → `md5_hex(pin)` → 官方 ARM64 编码例程 → base64），然后到 App「设置 → 车控凭证」粘贴保存即可。凭证只存本机 Keychain；修改车控密码后需重新生成。凭证通道的流程：`POST /app-api/api/v3.0/vehicle/security/generate-token`（`{"eventType":2,"securityPwd":"…","version":1}`）换 `securityToken`，再带 `securityToken` 头 `POST /app-api/api/v3.0/vehicle/remote-ctrl/timely`。

## 平台与指令支持

App 登录后会从车辆列表拿到 `belongPlatform`，自动走对应通道：

| 平台 | 远控通道 | 可用指令 |
|---|---|---|
| `beantech` | BeanTech `T5/sendCmd`（鸣笛 / 闪灯走 `remote-ctrl/timely`） | 全部：锁 / 解锁、空调 + 温度、除霜、方向盘加热、座椅加热 / 通风、关窗、关天窗、启动 / 熄火、寻车 |
| `navinfo` / `gtsp` / 其他 | AutoAI 通用指令（`ti.gwm.com.cn:8443/tsp/ead`） | 锁 / 解锁、关全车窗、关天窗、鸣笛、闪灯、鸣笛+闪灯、远程启动 / 熄火；gtsp 平台空调映射为启动 / 熄火 |

哈弗 H6 三代具体归属哪个平台由长城后台按车型 / 年款分配，App 会自动适配并在界面上按平台隐藏或改写不可用项；已默认把「不支持」提示做成可读文案，不会静默失败。

## 协议要点（移植自上游）

1. **登录**：`gapp-api.gwmapp-h.com` 发短信验证码 + 短信登录（请求体用 `G_A(...)` AES 信封加密：OpenSSL `Salted__` 派生，MD5 迭代派生 key/iv），拿到 `gToken / gRefreshToken / ssoToken / userId`。
2. **下游会话**：`gw-app-gateway.gwmapp-h.com` 的 BeanTech SSO 登录（`bt-auth-sign` = SHA-256 的 Java URL 编码签名）拿 `accessToken`；`tsp/v1/proxy/navinfo/GW.M.APP_LOGIN` 拿 `tokenId`。两者是短命会话，失效时先重初始化再退回 `refreshToken`。
3. **车况**：`GET /app-api/api/v3.0/vehicle/getLastStatus?vin=`，BeanTech 签名，响应字段统一转小写解析（兼容 v2.0 / v3.0 / gtsp 差异）。
4. **远控**：BeanTech 签名 / AutoAI HMAC-SHA1 签名，请求参数与签名算法见 `Sources/Core/GWSign.swift`，测试向量见 `Tests/ProtocolTests.swift`（全部由原版 Python 函数生成，CI 会校验）。

## 已知限制与风险

- 仅中国区账号；长城云端可能随时改版导致失效。
- 自签 App 无后台推送：车况更新依赖打开 App 后的轮询；如做 WidgetKit 小组件需 App Group（免费自签证书通常不支持，需要付费开发者证书或越狱环境，暂未加入）。
- 远控有延迟且依赖车辆网络信号；若连续下发同一指令，可能收到 `-114 上一条远控还在执行中`。
- 本项目与长城汽车、哈弗、华为等无任何关联；协议实现版权归上游作者，本项目仅供学习与个人自用。
