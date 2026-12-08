import XCTest
@testable import OMRCore

/// Kiem thu detector bang du lieu RGBA thuan (khong can ImageIO/CoreGraphics).
/// sample.rgba duoc sinh tu app/assets/sample.jpg bang Pillow.
final class DetectorTests: XCTestCase {
    private func loadRaw() throws -> (rgba: [UInt8], w: Int, h: Int) {
        guard let url = Bundle.module.url(forResource: "sample", withExtension: "rgba",
                                          subdirectory: "Fixtures") else {
            throw NSError(domain: "test", code: 1, userInfo: [NSLocalizedDescriptionKey: "missing sample.rgba"])
        }
        let data = try Data(contentsOf: url)
        guard let nl = data.firstIndex(of: 10) else { throw NSError(domain: "test", code: 2) }
        let header = String(decoding: data[..<nl], as: UTF8.self).split(separator: " ")
        guard header.count == 2, let w = Int(header[0]), let h = Int(header[1]) else {
            throw NSError(domain: "test", code: 3)
        }
        return ([UInt8](data[(nl + 1)...]), w, h)
    }

    private func loadConfig() throws -> ExamConfig {
        guard let url = Bundle.module.url(forResource: "exam_config", withExtension: "json",
                                          subdirectory: "Fixtures") else {
            throw NSError(domain: "test", code: 4)
        }
        return try JSONDecoder().decode(ExamConfig.self, from: Data(contentsOf: url))
    }

    func testSampleMatchesPythonReference() throws {
        let log = { (s: String) in FileHandle.standardError.write((s + "\n").data(using: .utf8)!) }
        log("[T] start")
        let raw = try loadRaw()
        log("[T] raw \(raw.w)x\(raw.h) bytes=\(raw.rgba.count)")
        XCTAssertEqual(raw.rgba.count, raw.w * raw.h * 4)
        let cfg = try loadConfig()
        log("[T] config ok")

        let scan = try OMRReader().readRGBA(raw.rgba, width: raw.w, height: raw.h,
                                            codeDigits: cfg.codeDigits, counts: cfg.counts)
        log("[T] scan ok \(scan.sbd) \(scan.examCode) \(scan.threshold)")
        XCTAssertEqual(scan.sbd, "01234567")
        XCTAssertEqual(scan.examCode, "0101")
        XCTAssertEqual(scan.stats.bubbles, 596)
        XCTAssertEqual(scan.threshold, 24)
        XCTAssertEqual(scan.fiducials, 8)
        XCTAssertEqual(scan.answers["I-1"], "A")
        XCTAssertEqual(scan.answers["II-1"], "ĐSĐS")
        XCTAssertEqual(scan.answers["III-1"], "1")
        XCTAssertTrue(scan.review.isEmpty, "review: \(scan.review)")
    }

    func testNativeScanGradesFullMarks() throws {
        let raw = try loadRaw(), cfg = try loadConfig()
        let scan = try OMRReader().readRGBA(raw.rgba, width: raw.w, height: raw.h,
                                            codeDigits: cfg.codeDigits, counts: cfg.counts)
        let record = ExamRecord(studentId: scan.sbd, examCode: scan.examCode,
                                answers: scan.answers, omrReview: scan.review)
        let graded = try Grader().grade(record: record, config: cfg)
        XCTAssertEqual(graded.total, 21.0)
        XCTAssertEqual(graded.maxTotal, 21.0)
        XCTAssertTrue(graded.issues.isEmpty)
    }
}
