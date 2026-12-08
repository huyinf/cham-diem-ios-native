import XCTest
@testable import OMRCore

final class GradeTests: XCTestCase {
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

    func testCsvHasBomAndHeader() throws {
        let cfg = try loadConfig()
        let r = try Grader().grade(record: ExamRecord(examCode: "0101"), config: cfg)
        let data = ReportExporter.csv([r])
        let text = String(decoding: data, as: UTF8.self)
        XCTAssertTrue(text.hasPrefix("\u{FEFF}studentId,name,class,examCode"))
        XCTAssertTrue(text.contains("\r\n"))
    }
}
