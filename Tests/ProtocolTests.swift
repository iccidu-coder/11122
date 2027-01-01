import XCTest
@testable import GWMKey

/// 协议移植校验：所有期望值均由 gwm_cn_ha 原版 Python 函数生成（见 docs/protocol-vectors.json）。
final class ProtocolTests: XCTestCase {

    // MARK: - 工具

    private func hexData(_ hex: String) -> Data {
        var data = Data()
        var index = hex.startIndex
        while index < hex.endIndex {
            let next = hex.index(index, offsetBy: 2)
            let byte = UInt8(hex[index..<next], radix: 16) ?? 0
            data.append(byte)
            index = next
        }
        return data
    }

    private func hexString(_ data: Data) -> String {
        data.map { String(format: "%02x", $0) }.joined()
    }

    // MARK: - DotNet JSON 编码

    func testDotNetEncodeSample() {
        let token = "tok\"<&>'+"
        let json = DotNetJSON.encode(.object([
            ("appType", .int(0)),
            ("deviceId", .string("A1B2C3D4E5F60718293A4B5C6D7E8F90")),
            ("phone", .string("13800138000")),
            ("ssoId", .string("user_1")),
            ("ssoToken", .string(token)),
        ]))
        XCTAssertEqual(
            json,
            "{\"appType\":0,\"deviceId\":\"A1B2C3D4E5F60718293A4B5C6D7E8F90\",\"phone\":\"13800138000\",\"ssoId\":\"user_1\",\"ssoToken\":\"tok\\u0022\\u003C\\u0026\\u003E\\u0027\\u002B\"}"
        )
    }

    func testDotNetUnicode() {
        let json = DotNetJSON.encode(.object([
            ("name", .string("锁车")),
            ("emoji", .string("😀")),
        ]))
        XCTAssertEqual(json, "{\"name\":\"\\u9501\\u8F66\",\"emoji\":\"\\uD83D\\uDE00\"}")
    }

    func testDotNetCommandPayload() {
        let json = DotNetJSON.encode(.object([
            ("vin", .string("LGWEF6A55PH123456")),
            ("seqNo", .string("abc")),
            ("sendType", .int(0)),
            ("commands", .array([.object([
                ("controlType", .string("VEHICLE_LOCK")),
                ("cmdBody", .null),
            ])])),
            ("isSaveConfig", .null),
        ]))
        XCTAssertEqual(
            json,
            "{\"vin\":\"LGWEF6A55PH123456\",\"seqNo\":\"abc\",\"sendType\":0,\"commands\":[{\"controlType\":\"VEHICLE_LOCK\",\"cmdBody\":null}],\"isSaveConfig\":null}"
        )
    }

    // MARK: - G-App 签名

    private let gappTimestamp = "1764585600000"
    private let deviceId = "A1B2C3D4E5F60718293A4B5C6D7E8F90"
    private let authorization = "Bearer xyz.abc.def"
    private let gappURL = "https://gapp-api.gwmapp-h.com/api-guser/v5/user/login-sms/send"
    private let gappRawBody = "{\"phone\":\"13800138000\",\"flag\":\"LOGIN\"}"

    private func gappHeaders(timestamp: String) -> [String: String] {
        [
            "Authorization": authorization,
            "SourceApp": "GWM",
            "SourceType": "ANDROID",
            "SourceAppVer": "2.1.5",
            "Timestamp": timestamp,
            "DeviceId": deviceId,
            "AppId": "GWM-APP-ANDROID-1100018",
            "NoteId": "145765423214576567716671",
        ]
    }

    func testDerivedSecretEven() {
        let secret = GWSign.derivedSecret(timestamp: gappTimestamp, deviceId: deviceId, authorization: authorization)
        XCTAssertEqual(secret, "E3*138%pb=GcflmhmsaA4WU^J-f&0Ofet8X_MyA1B2C3rer xy")
    }

    func testDerivedSecretOdd() {
        let secret = GWSign.derivedSecret(timestamp: "1764585600001", deviceId: deviceId, authorization: authorization)
        XCTAssertEqual(secret, "E3*138%pb=GcflmhmsaA4WU^J-f&0OfebK9rm81B2C3Drer xy")
    }

    func testGAppSignEven() {
        let sign = GWSign.defaultSign(method: "POST", url: gappURL, rawBody: gappRawBody, headers: gappHeaders(timestamp: gappTimestamp))
        XCTAssertEqual(sign, "ca36ed7ec502201795d3189d3b880c926bda65717303aa3945ff8dbb030a51e4")
    }

    func testGAppSignOdd() {
        let sign = GWSign.defaultSign(method: "POST", url: gappURL, rawBody: gappRawBody, headers: gappHeaders(timestamp: "1764585600001"))
        XCTAssertEqual(sign, "7eeeea9bfdd58e98e489498a3602cf4323308785905d560830ee4d7c65793a77")
    }

    // MARK: - BeanTech 签名

    func testBeanTechSigns() {
        let nonce = "0123456789abcdef"
        let ts = "1764585600123"

        XCTAssertEqual(
            GWSign.beanTechSign(method: "POST", path: "/app-api/api/v1.0/userAuth/loginSSOAccount", nonce: nonce, timestamp: ts,
                                parameter: "json={\"appType\":0,\"deviceId\":\"A1B2C3D4E5F60718293A4B5C6D7E8F90\",\"phone\":\"13800138000\",\"ssoId\":\"user_1\",\"ssoToken\":\"tok\\u0022\\u003C\\u0026\\u003E\\u0027\\u002B\"}"),
            "970dfb3f509f9de2acbb892fd407623304fe5da993dbfa810e32a5ecbace3deb"
        )
        XCTAssertEqual(
            GWSign.beanTechSign(method: "GET", path: "/app-api/api/v3.0/vehicle/getLastStatus", nonce: nonce, timestamp: ts,
                                parameter: "vin=LGWEF6A55PH123456"),
            "a4a16d5ae32df7eb7cabede3b347557affe99666f1b2ff8fd7d5af98a3941387"
        )
        XCTAssertEqual(
            GWSign.beanTechSign(method: "POST", path: "/app-api/api/v1.0/vehicle/T5/sendCmd", nonce: nonce, timestamp: ts,
                                parameter: "json={\"vin\":\"LGWEF6A55PH123456\",\"seqNo\":\"abc\"}"),
            "79e8e9e99e2bdd4075c5c17e1be19fb49e5dd2d714d5d1f807cd8fdf9be80f08"
        )
        XCTAssertEqual(
            GWSign.beanTechSign(method: "GET", path: "/app-api/api/v1.0/vehicle/getRemoteCtrlResultT5", nonce: nonce, timestamp: ts,
                                parameter: "seqno=abc123"),
            "6582ad056013e88d66041fc4ed973e791126c4b961d658373b020952993ca0d2"
        )
    }

    // MARK: - AutoAI 签名

    func testAutoAISign() {
        XCTAssertEqual(GWSign.autoAiSign(timestamp: "1764585600123"), "V5EjIhQd4wLlK+q29gRPBwrAFxA=")
    }

    // MARK: - G_A 信封

    func testGADeriveKeyIV() {
        let (key, iv) = GWCrypto.deriveKeyIV(password: GWCrypto.gAppPasswords[1]!, salt: hexData("0123456789abcdef"))
        XCTAssertEqual(hexString(key), "dc66497eaac59176c868f5e35481a51419ff99dbeb37ecdf6e58631cf5679afe")
        XCTAssertEqual(hexString(iv), "d0aa7daa92b98f59864cbc37d9f0e7b4")
    }

    func testGADecryptKnownVector() throws {
        let wrapped = "G_A(U2FsdGVkX18BI0VniavN7ytxeyE/iIJwzcBEdDWrEblo6Agpk8NAt/PbI96az/VxL8qnXZV4ybvtoeXFscbBKg==,1)"
        let plain = try GWCrypto.decryptGA(wrapped)
        XCTAssertEqual(plain, "{\"code\":\"123456\",\"phone\":\"13800138000\"}")
    }

    func testGAEncryptMatchesVector() throws {
        let wrapped = try GWCrypto.encryptGA(
            "{\"code\":\"123456\",\"phone\":\"13800138000\"}",
            keyId: 1,
            salt: hexData("0123456789abcdef")
        )
        XCTAssertEqual(wrapped, "G_A(U2FsdGVkX18BI0VniavN7ytxeyE/iIJwzcBEdDWrEblo6Agpk8NAt/PbI96az/VxL8qnXZV4ybvtoeXFscbBKg==,1)")
    }

    func testGAPlaintextPassthrough() throws {
        XCTAssertEqual(try GWCrypto.decryptGA("plain-text"), "plain-text")
    }

    func testGARandomSaltRoundTrip() throws {
        let plain = "{\"vin\":\"LGWEF6A55PH123456\",\"phone\":\"13800138000\"}"
        let wrapped = try GWCrypto.encryptGA(plain, keyId: 2)
        XCTAssertEqual(try GWCrypto.decryptGA(wrapped), plain)
    }

    // MARK: - 车况解析

    func testStatusParse() throws {
        let json = """
        {
          "acquisitionTime": 1764585600000,
          "latitude": 32.9,
          "longitude": 115.8,
          "vehicleStatusInfo": {
            "remainOil": "45,L",
            "preMileage": "520,km",
            "remainElectricPercent": "80,%",
            "mileage": "12345,km",
            "avgFuelConse": "8.5,L/100km",
            "avrgEgyCns": null,
            "bmsPackVolt": null,
            "cbnTemp": "26,℃",
            "engineSts": "0",
            "power": "OFF",
            "hcuGearSts": "P",
            "esclLockSts": "0",
            "door": {
              "mainDrveDoorSts": "0",
              "viceDoorSts": "0",
              "lbDoorSts": "1",
              "rbDoorSts": "0",
              "backDoorSts": "0",
              "mainDrveDoorLockSts": "0"
            },
            "windows": {
              "lfWinPosnSts": "1",
              "rfWinPosnSts": "2",
              "lbWinPosnSts": "1",
              "rbWinPosnSts": "1",
              "skyLightSts": "3",
              "fWinHeatSts": "0"
            },
            "airConditionSts": "0",
            "airConditionAutoModeNaSts": "1",
            "frontFrost": "0",
            "backFrost": "0",
            "lighting": {"nearBeamSts": "--", "farBeamSts": "0"},
            "steerWheelHeat": "0",
            "cabinClean": "0",
            "seat": {
              "mainDriverSeatHeatSts": "0",
              "mainDriverSeatVentSts": "0",
              "viceSeatHeatSts": "0",
              "viceSeatVentSts": "0",
              "lbSeatHeatSts": "0",
              "rbSeatHeatSts": "0"
            },
            "tirePress": {
              "lfTirePressVal": "273,kPa",
              "rfTirePressVal": "272,kPa",
              "lbTirePressVal": "271,kPa",
              "rbTirePressVal": "270,kPa",
              "lfTirePressIndcrSts": "0",
              "rfTirePressIndcrSts": "0",
              "lbTirePressIndcrSts": "0",
              "rbTirePressIndcrSts": "0"
            },
            "tireTemp": {
              "lfTireTempVal": "23,℃",
              "rfTireTempVal": "24,℃",
              "lbTireTempVal": "22,℃",
              "rbTireTempVal": "22,℃"
            },
            "vehicleAntiTheftStatus": "1",
            "oilAlarmSts": "0",
            "enginedoorSts": "0",
            "oilQty": "6",
            "tboxState": "online",
            "gpsSwitchOn": "1",
            "charge": {"evContnsDistance": null}
          }
        }
        """
        let object = try JSONSerialization.jsonObject(with: Data(json.utf8))
        let raw = object as? [String: Any] ?? [:]
        let st = VehicleStatus.parse(raw)

        XCTAssertEqual(st.acquisitionTime, 1764585600000)
        XCTAssertEqual(st.gpsSwitchOn, true)
        XCTAssertEqual(st.tboxStatus, "online")
        XCTAssertEqual(st.fuelGauge, 6)
        XCTAssertEqual(st.fuelVolume, 45)
        XCTAssertEqual(st.fuelRange, 520)
        XCTAssertEqual(st.batteryPercent, 80)
        XCTAssertEqual(st.mileage, 12345)
        XCTAssertNil(st.evRange)
        XCTAssertEqual(st.avgFuelConsumption, 8.5)
        XCTAssertNil(st.avgEnergyConsumption)
        XCTAssertNil(st.batteryVoltage)
        XCTAssertEqual(st.cabinTemp, 26)
        XCTAssertEqual(st.engineState, "0")
        XCTAssertEqual(st.powerState, "OFF")
        XCTAssertEqual(st.gear, "P")

        XCTAssertEqual(st.doorsLocked, true)
        XCTAssertEqual(st.doorFrontLeft, false)
        XCTAssertEqual(st.doorFrontRight, false)
        XCTAssertEqual(st.doorRearLeft, true)
        XCTAssertEqual(st.doorRearRight, false)
        XCTAssertEqual(st.doorTrunk, false)
        XCTAssertEqual(st.hood, false)

        XCTAssertEqual(st.windowFrontLeft, false)
        XCTAssertEqual(st.windowFrontRight, true)
        XCTAssertEqual(st.windowRearLeft, false)
        XCTAssertEqual(st.windowRearRight, false)
        XCTAssertEqual(st.sunroof, false)
        XCTAssertEqual(st.windshieldHeat, false)

        XCTAssertEqual(st.airConditioner, false)
        XCTAssertEqual(st.acAutoMode, true)
        XCTAssertEqual(st.frontDefroster, false)
        XCTAssertEqual(st.rearDefroster, false)
        XCTAssertNil(st.lowBeam)
        XCTAssertEqual(st.highBeam, false)
        XCTAssertEqual(st.steerWheelHeat, false)
        XCTAssertEqual(st.cabinClean, false)

        XCTAssertEqual(st.seatHeatDriver, false)
        XCTAssertEqual(st.seatVentDriver, false)
        XCTAssertEqual(st.seatHeatPassenger, false)
        XCTAssertEqual(st.seatVentPassenger, false)
        XCTAssertEqual(st.seatHeatRearLeft, false)
        XCTAssertEqual(st.seatHeatRearRight, false)

        XCTAssertEqual(st.tirePressureFL, 273)
        XCTAssertEqual(st.tirePressureFR, 272)
        XCTAssertEqual(st.tirePressureRL, 271)
        XCTAssertEqual(st.tirePressureRR, 270)
        XCTAssertEqual(st.tirePressureAlarmFL, false)
        XCTAssertEqual(st.tirePressureAlarmFR, false)
        XCTAssertEqual(st.tirePressureAlarmRL, false)
        XCTAssertEqual(st.tirePressureAlarmRR, false)
        XCTAssertEqual(st.tireTempFL, 23)
        XCTAssertEqual(st.tireTempFR, 24)
        XCTAssertEqual(st.tireTempRL, 22)
        XCTAssertEqual(st.tireTempRR, 22)

        XCTAssertEqual(st.antitheft, true)
        XCTAssertEqual(st.oilAlarm, false)
    }

    // MARK: - 平台/命令工厂基础检查

    func testPlatformClassification() {
        XCTAssertTrue(GWPlatform(raw: "BeanTech").usesBeanTech)
        XCTAssertFalse(GWPlatform(raw: "navinfo").usesBeanTech)
        XCTAssertFalse(GWPlatform(raw: "navinfo").mapsACToEngine)
        XCTAssertTrue(GWPlatform(raw: "gtsp").mapsACToEngine)
        XCTAssertEqual(GWPlatform(raw: "").kind, .unknown)
    }

    func testCommandsHaveExpectedControlTypes() {
        XCTAssertEqual(CarCommands.lock().controlType, "VEHICLE_LOCK")
        XCTAssertEqual(CarCommands.unlock().controlType, "VEHICLE_UNLOCK")
        XCTAssertEqual(CarCommands.sunroofClose().controlType, "SKYLIGNT_CLOSE")
        XCTAssertEqual(CarCommands.acStart(temp: 40).controlType, "AIR_CONDITIONER_START")
        // 温度被钳制到 17~31
        if let body = CarCommands.acStart(temp: 40).cmdBody {
            let temp = body.first(where: { $0.0 == "temperature" })?.1
            if case .int(let v)? = temp {
                XCTAssertEqual(v, 31)
            } else {
                XCTFail("temperature 参数缺失")
            }
        } else {
            XCTFail("cmdBody 缺失")
        }
    }

    // MARK: - BeanTech 安全凭证通道（550002 修复）

    func testBeanTechTokenBody() {
        XCTAssertEqual(
            GWMClient.beanTechTokenBody(credential: "Zm9vYmFy"),
            "{\"eventType\":2,\"securityPwd\":\"Zm9vYmFy\",\"version\":1}"
        )
    }

    func testBeanTechAuthorizedPayloadOmitsNilCmdBody() {
        XCTAssertEqual(
            GWMClient.beanTechAuthorizedPayload(vin: "LGWEF6A55PH123456", seqNo: "seq1", spec: CarCommands.lock()),
            "{\"vin\":\"LGWEF6A55PH123456\",\"seqNo\":\"seq1\",\"sendType\":0,\"commands\":[{\"controlType\":\"VEHICLE_LOCK\"}]}"
        )
    }

    func testBeanTechAuthorizedPayloadWithCmdBody() {
        XCTAssertEqual(
            GWMClient.beanTechAuthorizedPayload(vin: "LGWEF6A55PH123456", seqNo: "seq1", spec: CarCommands.acStart(temp: 24)),
            "{\"vin\":\"LGWEF6A55PH123456\",\"seqNo\":\"seq1\",\"sendType\":0,\"commands\":[{\"controlType\":\"AIR_CONDITIONER_START\",\"cmdBody\":{\"allowStartEng\":1,\"operationTime\":900,\"temperature\":24}}]}"
        )
    }

    // MARK: - 车控凭证格式校验（551101 修复）

    func testCredentialNormalization() {
        let valid = String(repeating: "A", count: 63) + "+"
        XCTAssertEqual(SessionStore.normalizeBeanTechCredential(valid), valid)
        // encode_pin.py 的整行输出：自动截取 `->` 之后的凭证
        XCTAssertEqual(SessionStore.normalizeBeanTechCredential("123456 -> " + valid), valid)
        // 带换行 / 空格的粘贴
        XCTAssertEqual(SessionStore.normalizeBeanTechCredential("  " + valid + "\n"), valid)
        // 6 位车控密码、长度不对、含非法字符 都视为非法
        XCTAssertNil(SessionStore.normalizeBeanTechCredential("123456"))
        XCTAssertNil(SessionStore.normalizeBeanTechCredential(String(repeating: "A", count: 63)))
        XCTAssertNil(SessionStore.normalizeBeanTechCredential(String(repeating: "A", count: 64) + "="))
        XCTAssertNil(SessionStore.normalizeBeanTechCredential(String(repeating: "A", count: 63) + "="))
        XCTAssertNil(SessionStore.normalizeBeanTechCredential(""))
    }
}
