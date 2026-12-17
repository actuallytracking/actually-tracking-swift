import XCTest
@testable import ActuallyTracking

/// Records every request URLSession.shared makes and answers 200.
final class RecordingProtocol: URLProtocol {
    static var requests: [URLRequest] = []
    static var bodies: [[String: Any]] = []
    private static let lock = NSLock()

    static func reset() {
        lock.lock()
        requests = []
        bodies = []
        lock.unlock()
    }

    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        let data = request.httpBody ?? request.httpBodyStream.map(Self.read) ?? Data()
        let json = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] ?? [:]
        Self.lock.lock()
        Self.requests.append(request)
        Self.bodies.append(json)
        Self.lock.unlock()
        let response = HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: Data("{}".utf8))
        client?.urlProtocolDidFinishLoading(self)
    }

    override func stopLoading() {}

    private static func read(_ stream: InputStream) -> Data {
        stream.open()
        defer { stream.close() }
        var data = Data()
        let size = 4096
        let buffer = UnsafeMutablePointer<UInt8>.allocate(capacity: size)
        defer { buffer.deallocate() }
        while stream.hasBytesAvailable {
            let read = stream.read(buffer, maxLength: size)
            if read <= 0 { break }
            data.append(buffer, count: read)
        }
        return data
    }
}

final class ActuallyTrackingTests: XCTestCase {
    override func setUp() {
        super.setUp()
        URLProtocol.registerClass(RecordingProtocol.self)
        RecordingProtocol.reset()
        ActuallyTracking.clear()
        ActuallyTracking.initialize(options: .init(
            clientId: "client-1",
            clientSecret: "secret-1",
            apiUrl: "https://api.example.test"
        ))
    }

    override func tearDown() {
        URLProtocol.unregisterClass(RecordingProtocol.self)
        super.tearDown()
    }

    private func waitForRequests(_ count: Int) {
        let deadline = Date().addingTimeInterval(5)
        while RecordingProtocol.bodies.count < count, Date() < deadline {
            RunLoop.current.run(until: Date().addingTimeInterval(0.05))
        }
    }

    func testTrackSendsBrandHeadersAndPayload() throws {
        ActuallyTracking.track(name: "signup_completed", properties: ["plan": "pro"])
        waitForRequests(1)

        let request = try XCTUnwrap(RecordingProtocol.requests.first)
        XCTAssertEqual(request.url?.absoluteString, "https://api.example.test/track")
        XCTAssertEqual(request.value(forHTTPHeaderField: "actuallytracking-client-id"), "client-1")
        XCTAssertEqual(request.value(forHTTPHeaderField: "actuallytracking-client-secret"), "secret-1")
        XCTAssertEqual(request.value(forHTTPHeaderField: "actuallytracking-sdk-name"), "swift")
        XCTAssertEqual(request.value(forHTTPHeaderField: "actuallytracking-sdk-version"), ActuallyTracking.sdkVersion)

        let body = try XCTUnwrap(RecordingProtocol.bodies.first)
        XCTAssertEqual(body["type"] as? String, "track")
        let payload = try XCTUnwrap(body["payload"] as? [String: Any])
        XCTAssertEqual(payload["name"] as? String, "signup_completed")
        XCTAssertEqual((payload["properties"] as? [String: Any])?["plan"] as? String, "pro")
    }

    func testScreenViewRecordsThePath() throws {
        ActuallyTracking.screenView(path: "/settings", properties: ["tab": "billing"])
        waitForRequests(1)

        let payload = try XCTUnwrap(RecordingProtocol.bodies.first?["payload"] as? [String: Any])
        XCTAssertEqual(payload["name"] as? String, "screen_view")
        let properties = try XCTUnwrap(payload["properties"] as? [String: Any])
        XCTAssertEqual(properties["__path"] as? String, "/settings")
        XCTAssertEqual(properties["tab"] as? String, "billing")
    }

    func testEventsCarryTheLastScreen() throws {
        ActuallyTracking.screenView(path: "/checkout")
        ActuallyTracking.track(name: "coupon_applied")
        waitForRequests(2)

        let event = try XCTUnwrap(RecordingProtocol.bodies.first {
            ($0["payload"] as? [String: Any])?["name"] as? String == "coupon_applied"
        })
        let properties = (event["payload"] as? [String: Any])?["properties"] as? [String: Any]
        XCTAssertEqual(properties?["__path"] as? String, "/checkout")
    }

    func testIdentifyMergesGlobalPropertiesAndTagsLaterEvents() throws {
        ActuallyTracking.setGlobalProperties(["app": "ios"])
        ActuallyTracking.identify(payload: IdentifyPayload(
            profileId: "user-42",
            email: "a@example.com",
            properties: ["plan": AnyCodable("pro")]
        ))
        ActuallyTracking.track(name: "opened_settings")
        waitForRequests(2)

        let identify = try XCTUnwrap(RecordingProtocol.bodies.first { $0["type"] as? String == "identify" })
        let identifyPayload = try XCTUnwrap(identify["payload"] as? [String: Any])
        XCTAssertEqual(identifyPayload["profileId"] as? String, "user-42")
        let properties = try XCTUnwrap(identifyPayload["properties"] as? [String: Any])
        XCTAssertEqual(properties["plan"] as? String, "pro")
        XCTAssertEqual(properties["app"] as? String, "ios")

        let track = try XCTUnwrap(RecordingProtocol.bodies.first { $0["type"] as? String == "track" })
        XCTAssertEqual((track["payload"] as? [String: Any])?["profileId"] as? String, "user-42")
    }
}
