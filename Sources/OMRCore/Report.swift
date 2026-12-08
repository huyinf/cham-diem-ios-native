import Foundation

public enum ReportExporter {
    /// Giong cot CSV cua omr/report.py (utf-8 co BOM, CRLF).
    public static func csv(_ results: [GradeResult]) -> Data {
        let header = ["studentId", "name", "class", "examCode", "objective", "objectiveMax",
                      "essayScore", "essayMax", "total", "maxTotal", "status", "issues"]
        var lines = [header.map(cell).joined(separator: ",")]
        for r in results {
            lines.append([
                r.studentId, r.name, r.studentClass, r.examCode,
                String(r.objective), String(r.objectiveMax),
                String(r.essayScore), String(r.essayMax),
                String(r.total), String(r.maxTotal), r.status,
                r.issues.joined(separator: " | ")
            ].map(cell).joined(separator: ","))
        }
        let text = "\u{FEFF}" + lines.joined(separator: "\r\n") + "\r\n"
        return Data(text.utf8)
    }

    private static func cell(_ v: String) -> String {
        let escaped = v.replacingOccurrences(of: "\"", with: "\"\"")
        return escaped.contains(where: { $0 == "," || $0 == "\"" || $0 == "\r" || $0 == "\n" })
            ? "\"\(escaped)\"" : escaped
    }
}
