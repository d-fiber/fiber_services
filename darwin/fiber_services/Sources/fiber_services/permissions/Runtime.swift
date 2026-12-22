import Foundation

enum Runtime {
  private static var loaded: [String: Bool] = [:]

  static func type(_ name: String, in framework: String) -> NSObject.Type? {
    guard load(framework) else { return nil }
    return NSClassFromString(name) as? NSObject.Type
  }

  static func responds(_ target: AnyObject, to name: String) -> Bool {
    guard let type = object_getClass(target) else { return false }
    return class_respondsToSelector(type, NSSelectorFromString(name))
  }

  static func int(_ target: AnyObject, _ name: String) -> Int? {
    typealias Call = @convention(c) (AnyObject, Selector) -> Int
    guard let call: Call = implementation(target, name) else { return nil }
    return call(target, NSSelectorFromString(name))
  }

  static func int32(_ target: AnyObject, _ name: String) -> Int32? {
    typealias Call = @convention(c) (AnyObject, Selector) -> Int32
    guard let call: Call = implementation(target, name) else { return nil }
    return call(target, NSSelectorFromString(name))
  }

  static func bool(_ target: AnyObject, _ name: String) -> Bool? {
    typealias Call = @convention(c) (AnyObject, Selector) -> Bool
    guard let call: Call = implementation(target, name) else { return nil }
    return call(target, NSSelectorFromString(name))
  }

  static func int(_ target: AnyObject, _ name: String, integer: Int) -> Int? {
    typealias Call = @convention(c) (AnyObject, Selector, Int) -> Int
    guard let call: Call = implementation(target, name) else { return nil }
    return call(target, NSSelectorFromString(name), integer)
  }

  static func int(_ target: AnyObject, _ name: String, object: AnyObject) -> Int? {
    typealias Call = @convention(c) (AnyObject, Selector, AnyObject) -> Int
    guard let call: Call = implementation(target, name) else { return nil }
    return call(target, NSSelectorFromString(name), object)
  }

  static func object(_ target: AnyObject, _ name: String) -> AnyObject? {
    typealias Call = @convention(c) (AnyObject, Selector) -> AnyObject?
    guard let call: Call = implementation(target, name) else { return nil }
    return call(target, NSSelectorFromString(name))
  }

  static func send(_ target: AnyObject, _ name: String) {
    typealias Call = @convention(c) (AnyObject, Selector) -> Void
    guard let call: Call = implementation(target, name) else { return }
    call(target, NSSelectorFromString(name))
  }

  @discardableResult
  static func send(_ target: AnyObject, _ name: String, _ first: AnyObject?) -> Bool {
    typealias Call = @convention(c) (AnyObject, Selector, AnyObject?) -> Void
    guard let call: Call = implementation(target, name) else { return false }
    call(target, NSSelectorFromString(name), first)
    return true
  }

  @discardableResult
  static func send(_ target: AnyObject, _ name: String, _ first: AnyObject?, _ second: AnyObject?) -> Bool {
    typealias Call = @convention(c) (AnyObject, Selector, AnyObject?, AnyObject?) -> Void
    guard let call: Call = implementation(target, name) else { return false }
    call(target, NSSelectorFromString(name), first, second)
    return true
  }

  @discardableResult
  static func send(_ target: AnyObject, _ name: String, integer: Int, _ second: AnyObject?) -> Bool {
    typealias Call = @convention(c) (AnyObject, Selector, Int, AnyObject?) -> Void
    guard let call: Call = implementation(target, name) else { return false }
    call(target, NSSelectorFromString(name), integer, second)
    return true
  }

  @discardableResult
  static func send(
    _ target: AnyObject, _ name: String, _ first: AnyObject?, _ second: AnyObject?, _ third: AnyObject?,
    _ fourth: AnyObject?
  ) -> Bool {
    typealias Call = @convention(c) (AnyObject, Selector, AnyObject?, AnyObject?, AnyObject?, AnyObject?) -> Void
    guard let call: Call = implementation(target, name) else { return false }
    call(target, NSSelectorFromString(name), first, second, third, fourth)
    return true
  }

  static func block<T>(_ block: T) -> AnyObject {
    unsafeBitCast(block, to: AnyObject.self)
  }

  private static func implementation<T>(_ target: AnyObject, _ name: String) -> T? {
    let selector = NSSelectorFromString(name)
    guard let type = object_getClass(target), class_respondsToSelector(type, selector),
      let implementation = class_getMethodImplementation(type, selector)
    else { return nil }
    return unsafeBitCast(implementation, to: T.self)
  }

  private static func load(_ framework: String) -> Bool {
    if let isLoaded = loaded[framework] { return isLoaded }
    let path = "/System/Library/Frameworks/\(framework).framework/\(framework)"
    let isLoaded = dlopen(path, RTLD_LAZY) != nil
    loaded[framework] = isLoaded
    return isLoaded
  }
}
