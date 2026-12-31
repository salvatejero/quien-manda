import StoreKitTest
import XCTest
@testable import QuienManda

final class TVTests: XCTestCase {
    func testParseCodes() throws {
        let json = #"[{"bundled":true,"type":"IR_REMOTE_BUNDLE_TYPE_AEP_N"},[{"name":"Num1","value":"AAAAAQAAAAEAAAAAAw=="},{"name":"Up","value":"AAAAAQAAAAEAAAB0Aw=="}]]"#
        let result = try JSONSerialization.jsonObject(with: Data(json.utf8)) as! [Any]
        XCTAssertEqual(try TV.parseCodes(result), ["Num1": "AAAAAQAAAAEAAAAAAw==", "Up": "AAAAAQAAAAEAAAB0Aw=="])
        XCTAssertThrowsError(try TV.parseCodes([]))
    }

    func testErrorCodesInPlainWords() {
        XCTAssertEqual(TV.Failure.http(40005).errorDescription, "La pantalla de la tele está apagada. Enciéndela y vuelve a probar.")
        XCTAssertFalse(TV.Failure.http(403).errorDescription!.contains("403"))
        XCTAssertNotEqual(TV.Failure.http(404).errorDescription, TV.Failure.http(12).errorDescription) // 404 = API caída, no orden sin soporte
        XCTAssertTrue(TV.Failure.http(41234).errorDescription!.contains("41234"))
    }

    func testTextFormError7MeansNoAndroidKeyboard() {
        guard case .noTextField = TV.textError(.http(7)) else { return XCTFail("7 debe ser noTextField") }
        guard case .http(401) = TV.textError(.http(401)) else { return XCTFail("otros errores no cambian") }
    }

    func testRetryOnlyOn404AndLostConnection() {
        XCTAssertTrue(TV.shouldRetry(TV.Failure.http(404)))
        XCTAssertTrue(TV.shouldRetry(URLError(.networkConnectionLost)))
        XCTAssertFalse(TV.shouldRetry(TV.Failure.http(401)))
        XCTAssertFalse(TV.shouldRetry(URLError(.timedOut)))
    }

    func testSoapWrapsCode() {
        XCTAssertTrue(TV.soap("ABC=").contains("<IRCCCode>ABC=</IRCCCode>"))
    }

    func testParseVolumePrefersSpeaker() {
        let result: [Any] = [[["target": "headphone", "volume": 5, "mute": false, "maxVolume": 100],
                              ["target": "speaker", "volume": 24, "mute": true, "maxVolume": 80]]]
        XCTAssertEqual(TV.parseVolume(result), TV.Volume(level: 24, max: 80, muted: true))
        XCTAssertNil(TV.parseVolume([]))
    }

    func testAppURIMatchesTitle() {
        let result: [Any] = [[["title": "YouTube", "uri": "yt"], ["title": "Prime Video", "uri": "pv", "icon": "http://tv/pv.png"]]]
        XCTAssertEqual(TV.app(result, named: "prime video")?["icon"] as? String, "http://tv/pv.png")
        XCTAssertNil(TV.app(result, named: "Plex"))
    }

    func testPanelAppsRoundTrip() {
        let apps = PanelApp.decode(PanelApp.defaults)
        XCTAssertEqual(apps.count, 8)
        XCTAssertEqual(apps[5], PanelApp(name: "Disney+", on: false))
        XCTAssertEqual(PanelApp.encode(apps), PanelApp.defaults)
    }

    func testPanelMergesWithTVApps() {
        let stored = [PanelApp(name: "Netflix", on: true), PanelApp(name: "HBO", on: true), PanelApp(name: "Plex", on: true)]
        let merged = PanelApp.merge(stored, titles: ["YouTube", "HBO Max", "Netflix"])
        XCTAssertEqual(merged, [PanelApp(name: "Netflix", on: true), PanelApp(name: "HBO Max", on: true), PanelApp(name: "YouTube", on: false)])
        XCTAssertEqual(PanelApp.merge(stored, titles: []), stored)
    }

    func testSavedTVMovesToNewIPWithoutDuplicates() {
        let list = [SavedTV(ip: "1", name: "Salón", psk: "", castID: "a"), SavedTV(ip: "9", name: "Viejo", psk: ""), SavedTV(ip: "2", name: "Cuarto", psk: "", castID: "b")]
        let moved = SavedTV.moving(list, castID: "a", to: "9")
        XCTAssertEqual(moved.map(\.ip), ["9", "2"])
        XCTAssertEqual(moved[0].name, "Salón")
        XCTAssertEqual(moved[0].castID, "a")
    }

    func testSavedTVDecodesOldJSONWithoutCastID() {
        let tvs = SavedTV.decode(#"[{"ip":"1.2.3.4","name":"Salón"}]"#)
        XCTAssertEqual(tvs.map(\.ip), ["1.2.3.4"])
        XCTAssertNil(tvs[0].castID)
        XCTAssertEqual(SavedTV.saving(SavedTV(ip: "1.2.3.4", name: "x", psk: ""), in: [SavedTV(ip: "1.2.3.4", name: "Salón", psk: "", castID: "a")])[0].castID, "a")
    }

    func testSavedTVsKeepNameAndMoveFirst() {
        let list = [SavedTV(ip: "1", name: "Salón", psk: ""), SavedTV(ip: "2", name: "Cuarto", psk: "")]
        let saved = SavedTV.saving(SavedTV(ip: "2", name: "BRAVIA", psk: "0000"), in: list)
        XCTAssertEqual(saved, [SavedTV(ip: "2", name: "Cuarto", psk: "0000"), SavedTV(ip: "1", name: "Salón", psk: "")])
        XCTAssertFalse(SavedTV.encode(saved).contains("0000")) // la PSK no se serializa: va al llavero
        XCTAssertEqual(SavedTV.decode(SavedTV.encode(saved)).map(\.name), ["Cuarto", "Salón"])
        XCTAssertEqual(SavedTV.decode(""), [])
    }

    func testParseInputsPrefersUserLabel() throws {
        let json = #"[[{"uri":"extInput:hdmi?port=1","title":"HDMI 1","label":"PlayStation","connection":true},{"uri":"extInput:hdmi?port=2","title":"HDMI 2","label":" ","connection":false},{"title":"sin uri"}]]"#
        let result = try JSONSerialization.jsonObject(with: Data(json.utf8)) as! [Any]
        XCTAssertEqual(TV.parseInputs(result), [TV.Input(uri: "extInput:hdmi?port=1", name: "PlayStation"), TV.Input(uri: "extInput:hdmi?port=2", name: "HDMI 2")])
        XCTAssertEqual(TV.parseInputs([]), [])
    }

    func testParsePlayingForHeader() {
        XCTAssertEqual(TV.parsePlaying(["uri": "tv:dvbt?trip=1.2.3", "dispNum": "005", "title": "La 1", "programTitle": "Telediario "]),
                       TV.Playing(key: "Tv", text: "005 · La 1 · Telediario"))
        XCTAssertEqual(TV.parsePlaying(["uri": "extInput:hdmi?port=2", "title": "HDMI 2", "programTitle": ""]), TV.Playing(key: "Hdmi2", text: "HDMI 2"))
        XCTAssertNil(TV.parsePlaying(["title": "sin uri"]))
    }

    func testInputKeyMatchesPlayingContent() {
        XCTAssertEqual(TV.inputKey(from: "extInput:hdmi?port=3"), "Hdmi3")
        XCTAssertEqual(TV.inputKey(from: "tv:dvbt?trip=1.2.3"), "Tv")
        XCTAssertEqual(TV.inputKey(from: "extInput:composite?port=1"), "extInput:composite?port=1")
    }

    func testAuthCookieFromSetCookie() {
        let url = URL(string: "http://192.0.2.20/sony/accessControl")!
        let response = HTTPURLResponse(url: url, statusCode: 200, httpVersion: nil,
                                       headerFields: ["Set-Cookie": "auth=abc123; Path=/sony/; Max-Age=1209600"])!
        XCTAssertEqual(TV.authCookie(response), "abc123")
    }

    func testKeychainRoundTrip() {
        Keychain.save("abc", "test-ip")
        XCTAssertEqual(Keychain.load("test-ip"), "abc")
        Keychain.save(nil, "test-ip")
        XCTAssertNil(Keychain.load("test-ip"))
    }

    func testPlainPSKMovesToKeychain() throws {
        let defaults = try XCTUnwrap(UserDefaults(suiteName: "test-psk"))
        defaults.removePersistentDomain(forName: "test-psk")
        defaults.set(#"[{"ip":"9.9.9.9","name":"Sala","psk":"secreto"}]"#, forKey: "tvs")
        defaults.set("secreto", forKey: "psk")
        defaults.set("9.9.9.9", forKey: "ip")
        SavedTV.migratePlainPSK(defaults)
        SavedTV.migratePlainPSK(defaults) // idempotente
        XCTAssertFalse(try XCTUnwrap(defaults.string(forKey: "tvs")).contains("secreto"))
        XCTAssertNil(defaults.string(forKey: "psk"))
        XCTAssertEqual(SavedTV.decode(try XCTUnwrap(defaults.string(forKey: "tvs"))).first?.psk, "secreto")
        Keychain.save(nil, "9.9.9.9", service: "tv-psk")
        defaults.removePersistentDomain(forName: "test-psk")
    }

    /// Los tres cafés existen en la configuración local, salen en el orden de `Coffee.ids` y son consumibles (se pueden repetir).
    /// La compra no se prueba aquí: `purchase()` necesita una escena en primer plano y desde xcodebuild se queda colgado (#1).
    /// Se prueba a mano en Xcode con `Tests/Cafe.storekit`.
    @MainActor
    func testCoffeeProducts() async throws {
        let session = try SKTestSession(configurationFileNamed: "Cafe")
        session.disableDialogs = true
        let products = await Coffee.products()
        XCTAssertEqual(products.map(\.id), Coffee.ids)
        XCTAssertTrue(products.allSatisfy { $0.type == .consumable })
    }

    /// Los trece idiomas del catálogo llegan al bundle (#46): si uno se cae del proyecto, la app sale en inglés sin avisar.
    func testIdiomas() {
        let esperados: Set = ["es", "en", "pt", "ca", "gl", "eu", "fr", "de", "it", "es-419", "en-GB", "pt-BR", "fr-CA"]
        XCTAssertEqual(esperados.subtracting(Bundle.main.localizations), [])
    }

    /// Un icono descargado una vez sale del disco aunque la TV ya no esté (ni la memoria).
    @MainActor
    func testIconDiskCache() async throws {
        let source = FileManager.default.temporaryDirectory.appending(path: "icono-prueba.png")
        try XCTUnwrap(UIImage(systemName: "tv")?.pngData()).write(to: source)
        try? FileManager.default.removeItem(at: Monogram.folder.appending(path: source.lastPathComponent))
        let downloaded = await Monogram.load(source)
        XCTAssertNotNil(downloaded)
        try FileManager.default.removeItem(at: source)
        Monogram.memory = [:]
        let fromDisk = await Monogram.load(source)
        XCTAssertNotNil(fromDisk)
    }

    /// Pasado el mes se vuelve a bajar; si la TV no responde, vale el icono caducado.
    @MainActor
    func testIconCacheExpires() async throws {
        let source = FileManager.default.temporaryDirectory.appending(path: "icono-caduca.png")
        let cached = Monogram.folder.appending(path: source.lastPathComponent)
        try XCTUnwrap(UIImage(systemName: "tv")?.pngData()).write(to: source)
        try? FileManager.default.removeItem(at: cached)
        _ = await Monogram.load(source)

        let old = Date.now.addingTimeInterval(-Monogram.maxAge - 60)
        try FileManager.default.setAttributes([.modificationDate: old], ofItemAtPath: cached.path)
        let newIcon = try XCTUnwrap(UIImage(systemName: "star")?.pngData())
        try newIcon.write(to: source)
        Monogram.memory = [:]
        _ = await Monogram.load(source)
        XCTAssertEqual(try Data(contentsOf: cached), newIcon)

        try FileManager.default.setAttributes([.modificationDate: old], ofItemAtPath: cached.path)
        try FileManager.default.removeItem(at: source)
        Monogram.memory = [:]
        let stale = await Monogram.load(source)
        XCTAssertNotNil(stale)
    }
}

/// Cookie del PIN caducada (#17): la TV da 401, se renueva con actRegister sin PIN y la orden se repite.
@MainActor
final class CookieRenewalTests: XCTestCase {
    /// TV falsa: acepta solo la cookie `valid`; actRegister sin PIN la entrega.
    final class FakeTV: URLProtocol {
        nonisolated(unsafe) static var paths: [String] = []
        nonisolated(unsafe) static var valid = "nueva"
        override class func canInit(with request: URLRequest) -> Bool { request.url?.host == "10.255.0.1" }
        override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
        override func startLoading() {
            let url = request.url!
            Self.paths.append(url.lastPathComponent)
            var status = 200, headers = ["Content-Type": "application/json"]
            var body = #"{"result":[],"id":1}"#
            if url.lastPathComponent == "accessControl" {
                headers["Set-Cookie"] = "auth=\(Self.valid); Path=/sony/; Max-Age=1209600"
            } else if request.value(forHTTPHeaderField: "Cookie") != "auth=\(Self.valid)" {
                status = 401
            } else if url.lastPathComponent == "system" {
                body = #"{"result":[{"model":"KD-TEST"},[{"name":"Confirm","value":"AAAA"}]],"id":1}"#
            }
            client?.urlProtocol(self, didReceive: HTTPURLResponse(url: url, statusCode: status, httpVersion: nil, headerFields: headers)!, cacheStoragePolicy: .notAllowed)
            client?.urlProtocol(self, didLoad: Data(body.utf8))
            client?.urlProtocolDidFinishLoading(self)
        }
        override func stopLoading() {}
    }

    override func setUp() { URLProtocol.registerClass(FakeTV.self); FakeTV.paths = []; FakeTV.valid = "nueva" }
    override func tearDown() { URLProtocol.unregisterClass(FakeTV.self); Keychain.save(nil, "10.255.0.1") }

    func testExpiredCookieIsRenewedWithoutPin() async throws {
        let tv = TV()
        tv.ip = "10.255.0.1"
        Keychain.save("caducada", tv.ip)
        try await tv.connect()
        XCTAssertEqual(Keychain.load(tv.ip), "nueva")
        XCTAssertEqual(FakeTV.paths.prefix(3), ["system", "accessControl", "system"])

        // A media sesión caduca la cookie: la tecla se reenvía tras renovarla.
        FakeTV.valid = "otra"
        FakeTV.paths = []
        try await tv.press(["Confirm"])
        XCTAssertEqual(FakeTV.paths, ["ircc", "accessControl", "ircc"])
        XCTAssertEqual(Keychain.load(tv.ip), "otra")
    }
}
