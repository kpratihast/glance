import Foundation

class CheckSuite { func tearDown() {} }
struct CheckFailure: Error {}

enum CheckLog {
    static let lock = NSLock()
    static var failures: [String] = []
    static func append(_ message: String) { lock.lock(); failures.append(message); lock.unlock() }
    static var count: Int { lock.lock(); defer { lock.unlock() }; return failures.count }
}

func fail(_ message: String, file: StaticString = #fileID, line: UInt = #line) {
    CheckLog.append("\(file):\(line): \(message)")
}
func expect(_ value: @autoclosure () -> Bool, _ message: String = "Expected true", file: StaticString = #fileID, line: UInt = #line) {
    if !value() { fail(message, file: file, line: line) }
}
func expectFalse(_ value: @autoclosure () -> Bool, _ message: String = "Expected false", file: StaticString = #fileID, line: UInt = #line) {
    if value() { fail(message, file: file, line: line) }
}
func expectEqual<T: Equatable>(_ first: @autoclosure () -> T, _ second: @autoclosure () -> T,
                                _ message: String = "Values differ", file: StaticString = #fileID, line: UInt = #line) {
    let a = first(), b = second()
    if a != b { fail("\(message): \(a) != \(b)", file: file, line: line) }
}
func expectNil<T>(_ value: @autoclosure () throws -> T?, _ message: String = "Expected nil", file: StaticString = #fileID, line: UInt = #line) {
    do { if try value() != nil { fail(message, file: file, line: line) } }
    catch { fail("Unexpected error: \(error)", file: file, line: line) }
}
func require<T>(_ value: @autoclosure () throws -> T?, file: StaticString = #fileID, line: UInt = #line) throws -> T {
    guard let value = try value() else { fail("Required value was nil", file: file, line: line); throw CheckFailure() }
    return value
}
func expectThrows(_ expression: @autoclosure () throws -> Any, _ message: String = "Expected an error",
                  file: StaticString = #fileID, line: UInt = #line, errorHandler: ((Error) -> Void)? = nil) {
    do { _ = try expression(); fail(message, file: file, line: line) }
    catch { errorHandler?(error) }
}
