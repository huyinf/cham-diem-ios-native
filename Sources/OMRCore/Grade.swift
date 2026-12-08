import Foundation

public enum GradeError: Error, LocalizedError {
    case missingExamCode(String)
    public var errorDescription: String? {
        switch self {
        case .missingExamCode(let code):
            return "Không tìm thấy mã đề '\(code)' trong cấu hình đã tải."
        }
    }
}

public struct Grader {
    public init() {}

    private func num(_ v: String?, _ dflt: Double) -> Double {
        guard let s = v else { return dflt }
        return Double(s.replacingOccurrences(of: ",", with: ".").trimmingCharacters(in: .whitespacesAndNewlines)) ?? dflt
    }
    private func round4(_ x: Double) -> Double { (x * 10000).rounded() / 10000 }
    private func sortedKeys(_ dict: [String: String]) -> [String] {
        dict.keys.sorted { ($0 as NSString).integerValue < ($1 as NSString).integerValue }
    }

    public func grade(record: ExamRecord, config: ExamConfig) throws -> GradeResult {
        let code = record.examCode.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let keys = config.keys[code] else { throw GradeError.missingExamCode(code) }

        let sc = config.scoring
        var obj = 0.0, objMax = 0.0, essay = 0.0, essayMax = 0.0
        var issues = record.omrReview
        var details: [GradeDetail] = []

        // Part I
        for k in sortedKeys(keys.I) {
            let exp = keys.I[k]!.uppercased()
            let raw = (record.answers["I-\(k)"] ?? "").uppercased()
            objMax += sc.MCQ
            if exp.count != 1 || !"ABCD".contains(exp) { issues.append("Thieu/sai dap an chuan cau I-\(k)") }
            if raw.isEmpty { issues.append("Thieu dap an cau I-\(k)") }
            let ok = !raw.isEmpty && !exp.isEmpty && raw == exp
            if ok { obj += sc.MCQ }
            details.append(GradeDetail(question: "I-\(k)", part: "I", type: "MCQ",
                                       expected: exp, given: raw, score: ok ? sc.MCQ : 0, max: sc.MCQ))
        }

        // Part II
        for k in sortedKeys(keys.II) {
            let exp = String(keys.II[k]!.uppercased().filter { $0 == "Đ" || $0 == "S" })
            let raw0 = record.answers["II-\(k)"] ?? ""
            let raw = String(raw0.filter { !$0.isWhitespace && $0 != "." && $0 != "-" }.uppercased())
            let cnt = max(1, exp.count)
            objMax += Double(cnt) * sc.TF
            if exp.isEmpty { issues.append("Thieu/sai dap an chuan cau II-\(k)") }
            if raw.isEmpty { issues.append("Thieu dap an cau II-\(k)") }
            var got = 0.0
            if !raw.isEmpty && !exp.isEmpty && raw.count == exp.count {
                for (a, b) in zip(raw, exp) where a == b { got += sc.TF }
            } else if !raw.isEmpty {
                issues.append("Dap an Dan/Sai cau II-\(k) sai so y (>\(exp.count) ky tu)")
            }
            obj += got
            details.append(GradeDetail(question: "II-\(k)", part: "II", type: "TF",
                                       expected: exp, given: raw0, score: round4(got),
                                       max: round4(Double(cnt) * sc.TF)))
        }

        // Part III
        for k in sortedKeys(keys.III) {
            let exp = keys.III[k]!
            let raw = record.answers["III-\(k)"] ?? ""
            objMax += sc.SA
            if exp.isEmpty || exp == "?" { issues.append("Thieu dap an chuan cau III-\(k)") }
            var ok = false
            if !raw.isEmpty {
                let a = raw.replacingOccurrences(of: ",", with: ".")
                let b = exp.replacingOccurrences(of: ",", with: ".")
                if let fa = Double(a), let fb = Double(b) {
                    ok = abs(fa - fb) <= sc.TOL
                } else {
                    ok = a.lowercased() == b.lowercased()
                }
                if !ok { issues.append("Cau III-\(k) chua khop dap an") }
            } else {
                issues.append("Thieu dap an cau III-\(k)")
            }
            if ok { obj += sc.SA }
            details.append(GradeDetail(question: "III-\(k)", part: "III", type: "SA",
                                       expected: exp, given: raw, score: ok ? sc.SA : 0, max: sc.SA))
        }

        // Part IV (essay, entered by hand)
        if let iv = keys.IV {
            let pairs: [(String, Double)] = {
                switch iv {
                case .count(let n):
                    return (1...max(0, n)).map { (String($0), 1.0) }
                case .mapping(let map):
                    return map.keys.sorted { ($0 as NSString).integerValue < ($1 as NSString).integerValue }
                        .map { ($0, map[$0] ?? sc.ESSAY) }
                }
            }()
            for (k, mx) in pairs {
                essayMax += mx
                guard let raw = record.essayScores["IV-\(k)"], !raw.isEmpty else {
                    issues.append("Chua cham tu luan cau IV-\(k)")
                    details.append(GradeDetail(question: "IV-\(k)", part: "IV", type: "ESSAY",
                                               expected: "chấm tay", given: "", score: 0, max: mx))
                    continue
                }
                var val = num(raw, -1)
                if val < 0 || val > mx + 1e-9 {
                    issues.append("Diem tu luan cau IV-\(k) khong hop le (toi da \(mx))")
                    val = 0
                }
                essay += val
                details.append(GradeDetail(question: "IV-\(k)", part: "IV", type: "ESSAY",
                                           expected: "chấm tay", given: raw, score: round4(val), max: mx))
            }
        }

        return GradeResult(
            studentId: record.studentId, name: record.name, studentClass: record.studentClass,
            examCode: code,
            objective: round4(obj), objectiveMax: round4(objMax),
            essayScore: round4(essay), essayMax: round4(essayMax),
            total: round4(obj + essay), maxTotal: round4(objMax + essayMax),
            issues: issues, details: details,
            status: issues.isEmpty ? "Đã chấm đủ" : "Cần kiểm tra"
        )
    }
}
