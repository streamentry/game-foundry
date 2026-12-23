// Seals and sends the usage statistics with what Apple's system provides: CryptoKit for
// AES-256-GCM and URLSession for HTTPS. No other encryption and no third-party code.
// Everything crosses to C as UTF-8 text; binary values are base64.
import CryptoKit
import Foundation

private func text(_ p: UnsafePointer<CChar>) -> String { String(cString: p) }
private func bytes(_ p: UnsafePointer<CChar>) -> Data? { Data(base64Encoded: text(p)) }

/// Ciphertext followed by the 16-byte tag, base64; empty when any input is wrong. Free with free().
@_cdecl("foundry_apple_seal")
public func seal(_ key: UnsafePointer<CChar>, _ nonce: UnsafePointer<CChar>, _ aad: UnsafePointer<CChar>, _ clear: UnsafePointer<CChar>) -> UnsafeMutablePointer<CChar>? {
    guard let k = bytes(key), k.count == 32, let n = bytes(nonce), n.count == 12, let a = bytes(aad), let c = bytes(clear),
          let gcmNonce = try? AES.GCM.Nonce(data: n),
          let box = try? AES.GCM.seal(c, using: SymmetricKey(data: k), nonce: gcmNonce, authenticating: a)
    else { return strdup("") }
    return strdup((box.ciphertext + box.tag).base64EncodedString())
}

/// Twelve fresh random bytes for one seal, base64.
@_cdecl("foundry_apple_nonce")
public func nonce() -> UnsafeMutablePointer<CChar>? { strdup(Data(AES.GCM.Nonce()).base64EncodedString()) }

/// One request at a time. The game asks for the outcome from its main loop; nothing calls back into it.
private final class Sender: NSObject, URLSessionTaskDelegate, URLSessionDataDelegate {
    static let shared = Sender()
    private let lock = NSLock()
    private var session: URLSession?
    /// Rises with every start and cancel, so work begun for an older one stops.
    private var turn = 0
    private let queue = DispatchQueue(label: "foundry.apple.net", qos: .utility)
    private var outcome: String?
    private var received = Data()
    private let maxBody = 65_536

    func start(url: String, body: String, seconds: Double) -> Bool {
        guard let target = URL(string: url), let host = target.host, !host.isEmpty, allowed(target) else { return false }
        cancel()
        lock.lock()
        let mine = turn
        lock.unlock()
        // The first session takes tens of milliseconds to make: keep that off the game's main thread.
        queue.async { self.run(target, body: body, seconds: seconds, turn: mine) }
        return true
    }

    private func run(_ target: URL, body: String, seconds: Double, turn mine: Int) {
        let config = URLSessionConfiguration.ephemeral
        config.httpShouldSetCookies = false
        config.httpCookieAcceptPolicy = .never
        config.urlCache = nil
        config.timeoutIntervalForRequest = seconds
        config.timeoutIntervalForResource = seconds
        var request = URLRequest(url: target)
        request.httpMethod = "POST"
        request.httpBody = Data(body.utf8)
        request.setValue("application/json", forHTTPHeaderField: "content-type")
        request.setValue("FoundryTelemetry", forHTTPHeaderField: "user-agent")
        // The system would list the player's own languages here.
        request.setValue("en", forHTTPHeaderField: "accept-language")
        let made = URLSession(configuration: config, delegate: self, delegateQueue: nil)
        lock.lock()
        let current = mine == turn
        if current { session = made }
        lock.unlock()
        guard current else { made.invalidateAndCancel(); return }
        made.dataTask(with: request).resume()
    }

    /// Nil while the request is running or when there is none.
    func take() -> String? {
        lock.lock()
        defer { lock.unlock() }
        let done = outcome
        outcome = nil
        return done
    }

    func cancel() {
        lock.lock()
        turn += 1
        let old = session
        session = nil
        outcome = nil
        received = Data()
        lock.unlock()
        old?.invalidateAndCancel()
    }

    private func allowed(_ url: URL) -> Bool {
        #if FOUNDRY_TEST
        if url.scheme == "http", url.host == "127.0.0.1" { return true }
        #endif
        return url.scheme == "https"
    }

    func urlSession(_ s: URLSession, dataTask: URLSessionDataTask, didReceive data: Data) {
        lock.lock()
        let mine = s === session
        if mine { received.append(data) }
        let tooLong = mine && received.count > maxBody
        lock.unlock()
        if tooLong { dataTask.cancel() }
    }

    /// Statistics go to the configured address or nowhere.
    func urlSession(_ s: URLSession, task: URLSessionTask, willPerformHTTPRedirection response: HTTPURLResponse, newRequest request: URLRequest, completionHandler: @escaping (URLRequest?) -> Void) {
        completionHandler(nil)
    }

    func urlSession(_ s: URLSession, task: URLSessionTask, didCompleteWithError error: Error?) {
        let http = error == nil ? task.response as? HTTPURLResponse : nil
        lock.lock()
        if s === session {
            let reply: [String: Any] = [
                "status": http?.statusCode ?? 0,
                "retry_after": http?.value(forHTTPHeaderField: "retry-after") ?? "",
                "body": http == nil ? "" : String(decoding: received, as: UTF8.self),
            ]
            let json = (try? JSONSerialization.data(withJSONObject: reply)) ?? Data("{\"status\":0}".utf8)
            outcome = String(decoding: json, as: UTF8.self)
            session = nil
            received = Data()
        }
        lock.unlock()
        s.finishTasksAndInvalidate()
    }
}

@_cdecl("foundry_apple_send")
public func send(_ url: UnsafePointer<CChar>, _ body: UnsafePointer<CChar>, _ seconds: UnsafePointer<CChar>) -> UnsafeMutablePointer<CChar>? {
    strdup(Sender.shared.start(url: text(url), body: text(body), seconds: min(60, max(1, Double(text(seconds)) ?? 10))) ? "started" : "")
}

@_cdecl("foundry_apple_take")
public func take() -> UnsafeMutablePointer<CChar>? { strdup(Sender.shared.take() ?? "") }

@_cdecl("foundry_apple_cancel")
public func cancel() -> UnsafeMutablePointer<CChar>? {
    Sender.shared.cancel()
    return strdup("")
}
