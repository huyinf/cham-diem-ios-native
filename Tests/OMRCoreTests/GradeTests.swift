import XCTest
@testable import OMRCore

final class GradeTests: XCTestCase {
    private func loadRawSample() throws -> (rgba: [UInt8], w: Int, h: Int) {
        guard let url = Bundle.module.url(forResource: "sample", withExtension: "rgba",
                                          subdirectory: "Fixtures") else {
            throw NSError(domain: "test", code: 1)
        }
        let data = try Data(contentsOf: url)
        guard let nl = data.firstIndex(of: 10) else { throw NSError(domain: "test", code: 2) }
        let parts = String(decoding: data[..<nl], as: UTF8.self).split(separator: " ")
        guard parts.count == 2, let w = Int(parts[0]), let h = Int(parts[1]) else {
            throw NSError(domain: "test", code: 3)
        }
        return ([UInt8](data[(nl + 1)...]), w, h)
    }

    private func loadConfig() throws -> ExamConfig {
        guard let url = Bundle.module.url(forResource: "exam_config", withExtension: "json",
                                          subdirectory: "Fixtures") else {
            throw NSError(domain: "test", code: 1, userInfo: [NSLocalizedDescriptionKey: "missing fixture"])
        }
        return try JSONDecoder().decode(ExamConfig.self, from: Data(contentsOf: url))
    }

    func testLayoutBubbleCountMatchesPython() {
        let all = Layout.allBubbleCenters(4)
        XCTAssertEqual(all.filter { $0.part == "sbd" }.count, 80)
        XCTAssertEqual(all.filter { $0.part == "code" }.count, 40)
        XCTAssertEqual(all.filter { $0.part == "I" }.count, 160)
        XCTAssertEqual(all.filter { $0.part == "II" }.count, 64)
        XCTAssertEqual(all.filter { $0.part == "III" }.count, 252)
        XCTAssertEqual(all.count, 596)
        // 3-digit: SBD 6 cols (-20) + ma de 3 cols (-10)
        XCTAssertEqual(Layout.allBubbleCount(3), 566)
    }

    func testFullMarksWhenEveryAnswerMatchesKey() throws {
        let cfg = try loadConfig()
        let key = try XCTUnwrap(cfg.keys["0101"])
        var answers: [String: String] = [:]
        for (q, a) in key.I { answers["I-\(q)"] = a }
        for (q, a) in key.II { answers["II-\(q)"] = a }
        for (q, a) in key.III { answers["III-\(q)"] = a }
        let record = ExamRecord(studentId: "01234567", examCode: "0101", answers: answers)

        let result = try Grader().grade(record: record, config: cfg)
        XCTAssertEqual(result.total, result.maxTotal)
        XCTAssertEqual(result.total, 21.0)
        XCTAssertTrue(result.issues.isEmpty)
        XCTAssertEqual(result.status, "Đã chấm đủ")
        XCTAssertEqual(result.details.count, 54)
    }

    func testMissingAnswerCreatesIssue() throws {
        let cfg = try loadConfig()
        let record = ExamRecord(studentId: "00000001", examCode: "0101")
        let result = try Grader().grade(record: record, config: cfg)
        XCTAssertFalse(result.issues.isEmpty)
        XCTAssertEqual(result.status, "Cần kiểm tra")
        XCTAssertLessThan(result.total, result.maxTotal)
    }

    func testUnknownExamCodeThrows() throws {
        let cfg = try loadConfig()
        XCTAssertThrowsError(try Grader().grade(record: ExamRecord(examCode: "9999"), config: cfg))
    }

    /// So sanh truc tiep voi ket qua goc cua omr/detect.py (PWA expected.json).
    func testNativeDetectorMatchesPythonReference() throws {
        let raw = try loadRawSample()
        XCTAssertEqual(raw.rgba.count, raw.w * raw.h * 4)
        let cfg = try loadConfig()
        let scan = try OMRReader().readRGBA(raw.rgba, width: raw.w, height: raw.h,
                                            codeDigits: cfg.codeDigits, counts: cfg.counts)
        XCTAssertEqual(scan.sbd, "01234567")
        XCTAssertEqual(scan.examCode, "0101")
        XCTAssertEqual(scan.stats.bubbles, 596)
        XCTAssertEqual(scan.threshold, 24)
        XCTAssertEqual(scan.fiducials, 8)
        XCTAssertEqual(scan.answers["I-1"], "A")
        XCTAssertEqual(scan.answers["II-1"], "ĐSĐS")
        XCTAssertEqual(scan.answers["III-1"], "1")
        XCTAssertTrue(scan.review.isEmpty, "review: \(scan.review)")

        let record = ExamRecord(studentId: scan.sbd, examCode: scan.examCode,
                                answers: scan.answers, omrReview: scan.review)
        let graded = try Grader().grade(record: record, config: cfg)
        XCTAssertEqual(graded.total, 21.0)
        XCTAssertEqual(graded.maxTotal, 21.0)
        XCTAssertTrue(graded.issues.isEmpty)
    }

    func testCsvHasBomAndHeader() throws {
        let cfg = try loadConfig()
        let r = try Grader().grade(record: ExamRecord(examCode: "0101"), config: cfg)
        let data = ReportExporter.csv([r])
        let text = String(decoding: data, as: UTF8.self)
        XCTAssertTrue(text.hasPrefix("\u{FEFF}studentId,name,class,examCode"))
        XCTAssertTrue(text.contains("\r\n"))
    }
}
