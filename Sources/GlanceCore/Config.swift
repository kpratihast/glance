import Foundation

public enum Config {
    public static let selectionPollInterval: TimeInterval = 0.25
    public static let selectionDebounce: TimeInterval = 0.5
    public static let visualSampleInterval: TimeInterval = 0.5
    public static let minimumRequestInterval: TimeInterval = 1
    public static let minuteLimit = 12
    public static let hourLimit = 300
    public static let presentationCooldown: TimeInterval = 0
    public static let failureCooldown: TimeInterval = 30
    public static let requestDeadline: TimeInterval = 15
    public static let outputTokens = 512
    public static let maximumResponseCharacters = 8_000
    public static let selectionCharacterLimit = 2_000
    public static let screenshotLongEdge = 1_024
    public static let sampleLongEdge = 256
    public static let visualMeanThreshold = 4.0
    public static let visualPixelThreshold = 18
    public static let visualBlockMeanThreshold = 12
    public static let fnTapDuration: TimeInterval = 0.25
    public static let fnDoubleTapInterval: TimeInterval = 0.35
}
