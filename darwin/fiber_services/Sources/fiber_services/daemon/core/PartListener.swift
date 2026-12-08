final class PartListener<Value: Equatable & Sendable> {
  private let read: () -> Value?
  private let start: (@escaping () -> Void) -> Void
  private let stop: () -> Void
  private let send: @MainActor (Value) async throws -> Void

  private var isListening = false
  private var lastSent: Value?

  init(
    read: @escaping () -> Value?,
    start: @escaping (@escaping () -> Void) -> Void,
    stop: @escaping () -> Void,
    send: @escaping @MainActor (Value) async throws -> Void
  ) {
    self.read = read
    self.start = start
    self.stop = stop
    self.send = send
  }

  deinit {
    listen(false)
  }

  @discardableResult
  func listen(_ isListening: Bool) -> Value? {
    guard isListening != self.isListening else { return isListening ? lastSent : nil }
    self.isListening = isListening
    if isListening {
      start { [weak self] in self?.reportIfChanged() }
      lastSent = read()
    } else {
      stop()
      lastSent = nil
    }
    return lastSent
  }

  func didRead(_ value: Value?) {
    guard isListening, let value = value else { return }
    lastSent = value
  }

  private func reportIfChanged() {
    guard isListening, let value = read(), value != lastSent else { return }
    lastSent = value
    let send = self.send
    Task { @MainActor in
      try? await send(value)
    }
  }
}
