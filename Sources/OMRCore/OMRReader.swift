import Foundation
import CoreGraphics

/// Ket qua doc o tu mot anh phieu (chua cham diem).
public struct InkStats: Codable, Sendable {
    public var min: Double, max: Double, mean: Double, bubbles: Int
    public init(min: Double = 0, max: Double = 0, mean: Double = 0, bubbles: Int = 0) {
        self.min = min; self.max = max; self.mean = mean; self.bubbles = bubbles
    }
}

public struct RawScanResult: Sendable {
    public var sbd: String
    public var examCode: String
    public var answers: [String: String]
    public var review: [String]
    public var sharpness: Double
    public var brightness: Double
    public var fiducials: Int
    public var cornerRatio: Double
    public var threshold: Double
    public var stats: InkStats

    public init(sbd: String = "", examCode: String = "", answers: [String: String] = [:],
                review: [String] = [], sharpness: Double = 0, brightness: Double = 0,
                fiducials: Int = 0, cornerRatio: Double = 0, threshold: Double = 0,
                stats: InkStats = InkStats()) {
        self.sbd = sbd; self.examCode = examCode; self.answers = answers; self.review = review
        self.sharpness = sharpness; self.brightness = brightness; self.fiducials = fiducials
        self.cornerRatio = cornerRatio; self.threshold = threshold; self.stats = stats
    }
}

public enum OMRReadError: Error, LocalizedError {
    case notPortedYet
    public var errorDescription: String? {
        "Lõi đọc ảnh (detect.py) chưa được port sang Swift. Dùng Core Image + Vision theo plan trong docs."
    }
}

/// API ong doc anh. Ban goc Python dung OpenCV; ban native se dung Vision/Core Image.
/// Day la hop dong giua UI va lõi doc de co the port dan tung ham ma khong doi UI.
public struct OMRReader {
    public init() {}

    public func read(image: CGImage, codeDigits: Int = 4, counts: Counts = Counts()) throws -> RawScanResult {
        try Detector.read(image, codeDigits: codeDigits, counts: counts)
    }

    public func readRGBA(_ rgba: [UInt8], width: Int, height: Int,
                         codeDigits: Int = 4, counts: Counts = Counts()) throws -> RawScanResult {
        try Detector.readRGBA(rgba, width: width, height: height,
                              codeDigits: codeDigits, counts: counts)
    }
}
