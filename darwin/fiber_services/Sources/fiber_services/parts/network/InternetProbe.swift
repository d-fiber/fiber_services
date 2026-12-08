import Foundation

final class InternetProbe {
  static let defaultUrl = URL(string: "https://captive.apple.com/hotspot-detect.html")!
  static let timeout: TimeInterval = 5

  private static let expectedBody = "Success"
  private static let uniqueQueryName = "_probe"

  private let session: URLSession
  private var task: URLSessionDataTask?
  private var generation = 0

  private(set) var requestCount = 0

  init(protocolClasses: [AnyClass] = []) {
    let configuration = URLSessionConfiguration.ephemeral
    configuration.requestCachePolicy = .reloadIgnoringLocalAndRemoteCacheData
    configuration.urlCache = nil
    configuration.httpCookieStorage = nil
    configuration.httpShouldSetCookies = false
    configuration.httpCookieAcceptPolicy = .never
    configuration.timeoutIntervalForRequest = Self.timeout
    configuration.timeoutIntervalForResource = Self.timeout
    configuration.waitsForConnectivity = false
    configuration.allowsConstrainedNetworkAccess = false
    if !protocolClasses.isEmpty {
      configuration.protocolClasses = protocolClasses + (configuration.protocolClasses ?? [])
    }
    session = URLSession(configuration: configuration, delegate: RedirectRefusal(), delegateQueue: .main)
  }

  deinit {
    session.invalidateAndCancel()
  }

  var isRunning: Bool {
    task != nil
  }

  func run(customUrl: URL?, completion: @escaping (ProbeVerdict?) -> Void) {
    cancel()
    let generation = self.generation
    let isCustom = customUrl != nil
    let url = customUrl.map(Self.unique(_:)) ?? Self.defaultUrl
    var request = URLRequest(
      url: url,
      cachePolicy: .reloadIgnoringLocalAndRemoteCacheData,
      timeoutInterval: Self.timeout
    )
    request.httpMethod = "GET"
    request.httpShouldHandleCookies = false
    let task = session.dataTask(with: request) { [weak self] data, response, error in
      guard let self = self, self.generation == generation else { return }
      self.task = nil
      completion(Self.verdict(data: data, response: response, error: error, isCustom: isCustom))
    }
    self.task = task
    requestCount += 1
    task.resume()
  }

  func cancel() {
    generation += 1
    task?.cancel()
    task = nil
  }

  static func verdict(data: Data?, response: URLResponse?, error: Error?, isCustom: Bool)
    -> ProbeVerdict?
  {
    if let error = error {
      return verdict(of: error, isCustom: isCustom)
    }
    guard let response = response as? HTTPURLResponse else { return nil }
    let status = response.statusCode
    if (300..<400).contains(status) || status == 511 {
      return .captive
    }
    let body = data ?? Data()
    if isCustom {
      if status == 204 { return .online }
      if status == 200 { return body.isEmpty ? .online : .captive }
      return nil
    }
    guard status == 200 else { return nil }
    return String(decoding: body, as: UTF8.self).contains(expectedBody) ? .online : .captive
  }

  static func verdict(of error: Error, isCustom: Bool) -> ProbeVerdict? {
    guard let error = error as? URLError else { return .degraded }
    if error.networkUnavailableReason == .constrained {
      return nil
    }
    switch error.code {
    case .timedOut, .cannotFindHost, .dnsLookupFailed, .cannotConnectToHost,
      .networkConnectionLost, .notConnectedToInternet, .cannotLoadFromNetwork:
      return .degraded
    case .secureConnectionFailed, .serverCertificateUntrusted, .serverCertificateHasBadDate,
      .serverCertificateHasUnknownRoot, .serverCertificateNotYetValid:
      return isCustom ? nil : .captive
    default:
      return nil
    }
  }

  static func unique(_ url: URL) -> URL {
    guard var components = URLComponents(url: url, resolvingAgainstBaseURL: false) else {
      return url
    }
    let stamp = String(Int64(ProcessInfo.processInfo.systemUptime * 1000))
    var items = components.queryItems ?? []
    items.removeAll { $0.name == uniqueQueryName }
    items.append(URLQueryItem(name: uniqueQueryName, value: stamp))
    components.queryItems = items
    return components.url ?? url
  }
}
