import Foundation
import CoreGraphics

/// Ket qua doc o tu mot anh phieu (chua cham diem).
public struct RawScanResult: Sendable {
    public var sbd: String
    public var examCode: String
    public var answers: [String: String]
    public var review: [String]
    public var sharpness: Double
    public var brightness: Double
    public var fiducials: Int

    public init(sbd: String = "", examCode: String = "", answers: [String: String] = [:],
                review: [String] = [], sharpness: Double = 0, brightness: Double = 0, fiducials: Int = 0) {
        self.sbd = sbd; self.examCode = examCode; self.answers = answers; self.review = review
        self.sharpness = sharpness; self.brightness = brightness; self.fiducials = fiducials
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
        // TODO(native-port): port thu tu tu omr/detect.py
        //  1. VNDetectContoursRequest tim 4 o dinh vi goc -> normalize toa do
        //  2. CIPerspectiveCorrection (hoac vimage) can ve 800x1130 * WORK_SCALE
        //  3. do muc tai tam o (Layout.allBubbleCenters), Otsu bang histogram
        //  4. decode theo cung thuat toan voi JS/Python
        throw OMRReadError.notPortedYet
    }
}
