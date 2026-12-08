import XCTest
import ImageIO
@testable import OMRCore

final class DetectorTests: XCTestCase {
    private func loadCG(_ name: String, ext: String) throws -> CGImage {
        guard let url = Bundle.module.url(forResource: name, withExtension: ext,
                                          subdirectory: "Fixtures") else {
            throw NSError(domain: "test", code: 1, userInfo: [NSLocalizedDescriptionKey: "missing \(name).\(ext)"])
        }
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil),
              let image = CGImageSourceCreateImageAtIndex(source, 0, nil) else {
            throw NSError(domain: "test", code: 2, userInfo: [NSLocalizedDescriptionKey: "cannot decode \(name)"])
        }
        return image
    }

    private func loadConfig() throws -> ExamConfig {
        guard let url = Bundle.module.url(forResource: "exam_config", withExtension: "json",
                                          subdirectory: "Fixtures") else {
            throw NSError(domain: "test", code: 3, userInfo: [NSLocalizedDescriptionKey: "missing config fixture"])
        }
        return try JSONDecoder().decode(ExamConfig.self, from: Data(contentsOf: url))
    }

    /// So sanh truc tiep voi ket qua goc cua omr/detect.py (expected.json cua ban PWA).
    func testSampleSheetMatchesPythonReference() throws {
        print("[TEST] start sample test")
        let cfg = try loadConfig()
        print("[TEST] config loaded")
        let image = try loadCG("sample", ext: "jpg")
        print("[TEST] image", image.width, image.height)
        let result = try OMRReader().read(image: image, codeDigits: 4, counts: cfg.counts)
        print("[TEST] read done", result.sbd, result.examCode, result.threshold, result.review.count)

        XCTAssertEqual(result.sbd, "01234567")
        XCTAssertEqual(result.examCode, "0101")
        XCTAssertEqual(result.stats.bubbles, 596)
        XCTAssertEqual(result.threshold, 24)
        XCTAssertEqual(result.fiducials, 8)
        XCTAssertEqual(result.answers["I-1"], "A")
        XCTAssertEqual(result.answers["II-1"], "ĐSĐS")
        XCTAssertEqual(result.answers["III-1"], "1")
        XCTAssertTrue(result.review.isEmpty, "review: \(result.review)")
    }

    func testGradeFromNativeScanGetsFullMarks() throws {
        let cfg = try loadConfig()
        let image = try loadCG("sample", ext: "jpg")
        let scan = try OMRReader().read(image: image, codeDigits: 4, counts: cfg.counts)
        let record = ExamRecord(studentId: scan.sbd, examCode: scan.examCode,
                                answers: scan.answers, omrReview: scan.review)
        let graded = try Grader().grade(record: record, config: cfg)
        XCTAssertEqual(graded.total, 21.0)
        XCTAssertEqual(graded.maxTotal, 21.0)
        XCTAssertTrue(graded.issues.isEmpty)
    }
}
