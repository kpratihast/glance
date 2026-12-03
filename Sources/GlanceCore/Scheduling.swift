import Foundation

public struct RequestBudget {
    public private(set) var attempts: [Date]
    public private(set) var lastPresented: Date?

    public init(attempts: [Date] = []) { self.attempts = attempts.sorted() }

    public mutating func prune(now: Date) {
        attempts.removeAll { now.timeIntervalSince($0) >= 3_600 }
    }

    public func nextEligible(at now: Date) -> Date {
        let hour = attempts.filter { now.timeIntervalSince($0) < 3_600 }.sorted()
        let minute = hour.filter { now.timeIntervalSince($0) < 60 }
        var next = now
        if let last = hour.last { next = max(next, last.addingTimeInterval(Config.minimumRequestInterval)) }
        if minute.count >= Config.minuteLimit { next = max(next, minute[minute.count - Config.minuteLimit].addingTimeInterval(60)) }
        if hour.count >= Config.hourLimit { next = max(next, hour[hour.count - Config.hourLimit].addingTimeInterval(3_600)) }
        if let shown = lastPresented { next = max(next, shown.addingTimeInterval(Config.presentationCooldown)) }
        return next
    }

    @discardableResult
    public mutating func reserve(now: Date) -> Bool {
        prune(now: now)
        guard nextEligible(at: now) <= now else { return false }
        attempts.append(now)
        return true
    }

    public mutating func presented(at now: Date) { lastPresented = now }
    public func count(at now: Date) -> Int { attempts.filter { now.timeIntervalSince($0) < 3_600 }.count }
}

/// A selection is consumed on dispatch, not when first observed or while rate-limited.
public struct SelectionTracker {
    public private(set) var fingerprint: String?
    public private(set) var since: TimeInterval = 0
    public private(set) var consumed = false
    private var retryAfter: TimeInterval = 0

    public init() {}

    public mutating func observe(_ value: String?, at now: TimeInterval) {
        guard value != fingerprint else { return }
        fingerprint = value
        since = now
        consumed = false
        retryAfter = 0
    }

    public func isReady(at now: TimeInterval) -> Bool {
        fingerprint != nil && !consumed && now - since >= Config.selectionDebounce && now >= retryAfter
    }

    public mutating func consume() { consumed = true }
    public mutating func transientFailure(at now: TimeInterval) {
        consumed = false
        retryAfter = now + Config.failureCooldown
    }
    public mutating func reset() { self = SelectionTracker() }
}

/// Revision checks remain necessary even when URLSession cancellation races a completion.
public struct ContextFence {
    public struct Ticket: Equatable { let session: UUID; let revision: UInt64 }
    private var session = UUID()
    public private(set) var revision: UInt64 = 0
    public init() {}
    public var ticket: Ticket { Ticket(session: session, revision: revision) }
    public mutating func change() { revision &+= 1 }
    public mutating func restart() { session = UUID(); revision = 0 }
    public func accepts(_ ticket: Ticket) -> Bool { self.ticket == ticket }
}

public enum InsightDedupe {
    public static func normalized(_ value: String) -> String {
        value.lowercased().split { !$0.isLetter && !$0.isNumber }.joined(separator: " ")
    }
    public static func isRepeat(_ text: String, previous: [String]) -> Bool {
        let normalized = normalized(text)
        let tokens = Set(normalized.split(separator: " "))
        return previous.suffix(5).contains { item in
            let other = self.normalized(item)
            if normalized == other { return true }
            let otherTokens = Set(other.split(separator: " "))
            let union = tokens.union(otherTokens)
            return !union.isEmpty && Double(tokens.intersection(otherTokens).count) / Double(union.count) >= 0.8
        }
    }
}

public struct VisualSignature: Equatable {
    public let pixels: [UInt8]
    public init(pixels: [UInt8]) { self.pixels = pixels }
    public func meaningfullyDiffers(from other: VisualSignature) -> Bool {
        guard pixels.count == other.pixels.count, !pixels.isEmpty else { return true }
        var sum = 0
        var changed = 0
        // Local blocks preserve small terminal errors that a whole-screen average can miss.
        var blockSum = 0
        var strongBlocks = 0
        for i in pixels.indices {
            let delta = abs(Int(pixels[i]) - Int(other.pixels[i]))
            sum += delta
            if delta > Config.visualPixelThreshold { changed += 1 }
            blockSum += delta
            if i % 64 == 63 {
                if blockSum > 64 * Config.visualBlockMeanThreshold { strongBlocks += 1 }
                blockSum = 0
            }
        }
        return Double(sum) / Double(pixels.count) > Config.visualMeanThreshold ||
            (changed >= max(32, pixels.count / 200) && strongBlocks >= 2)
    }
}
