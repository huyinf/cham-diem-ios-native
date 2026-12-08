import Foundation

public struct Counts: Codable, Sendable {
    public var I: Int
    public var II: Int
    public var III: Int

    public init(I: Int = 40, II: Int = 8, III: Int = 6) {
        self.I = I; self.II = II; self.III = III
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        I = try c.decodeIfPresent(Int.self, forKey: .I) ?? 40
        II = try c.decodeIfPresent(Int.self, forKey: .II) ?? 8
        III = try c.decodeIfPresent(Int.self, forKey: .III) ?? 6
    }
    private enum CodingKeys: String, CodingKey { case I, II, III }
}

public struct Scoring: Codable, Sendable {
    public var MCQ: Double
    public var TF: Double
    public var SA: Double
    public var ESSAY: Double
    public var TOL: Double

    public init(MCQ: Double = 0.25, TF: Double = 0.25, SA: Double = 0.5,
                ESSAY: Double = 1, TOL: Double = 0.01) {
        self.MCQ = MCQ; self.TF = TF; self.SA = SA; self.ESSAY = ESSAY; self.TOL = TOL
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        MCQ = try c.decodeIfPresent(Double.self, forKey: .MCQ) ?? 0.25
        TF = try c.decodeIfPresent(Double.self, forKey: .TF) ?? 0.25
        SA = try c.decodeIfPresent(Double.self, forKey: .SA) ?? 0.5
        ESSAY = try c.decodeIfPresent(Double.self, forKey: .ESSAY) ?? 1
        TOL = try c.decodeIfPresent(Double.self, forKey: .TOL) ?? 0.01
    }
    private enum CodingKeys: String, CodingKey { case MCQ, TF, SA, ESSAY, TOL }
}

public enum IVSpec: Codable, Sendable {
    case mapping([String: Double])
    case count(Int)

    public init(from decoder: Decoder) throws {
        if let single = try? decoder.singleValueContainer(),
           let n = try? single.decode(Int.self) {
            self = .count(n)
            return
        }
        let c = try decoder.container(keyedBy: DynamicKey.self)
        var map: [String: Double] = [:]
        for key in c.allKeys {
            if let v = try? c.decode(Double.self, forKey: key) { map[key.stringValue] = v }
        }
        self = .mapping(map)
    }
    public func encode(to encoder: Encoder) throws {
        switch self {
        case .count(let n):
            var c = encoder.singleValueContainer(); try c.encode(n)
        case .mapping(let map):
            var c = encoder.container(keyedBy: DynamicKey.self)
            for (k, v) in map { try c.encode(v, forKey: DynamicKey(stringValue: k)!) }
        }
    }
    private struct DynamicKey: CodingKey {
        var stringValue: String
        var intValue: Int? { nil }
        init?(stringValue: String) { self.stringValue = stringValue }
        init?(intValue: Int) { return nil }
    }
}

public struct KeySpec: Codable, Sendable {
    public var I: [String: String]
    public var II: [String: String]
    public var III: [String: String]
    public var IV: IVSpec?

    public init(I: [String: String] = [:], II: [String: String] = [:],
                III: [String: String] = [:], IV: IVSpec? = nil) {
        self.I = I; self.II = II; self.III = III; self.IV = IV
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        I = try c.decodeIfPresent([String: String].self, forKey: .I) ?? [:]
        II = try c.decodeIfPresent([String: String].self, forKey: .II) ?? [:]
        III = try c.decodeIfPresent([String: String].self, forKey: .III) ?? [:]
        IV = try c.decodeIfPresent(IVSpec.self, forKey: .IV)
    }
    private enum CodingKeys: String, CodingKey { case I, II, III, IV }
}

public struct ExamConfig: Codable, Sendable {
    public var codeDigits: Int
    public var counts: Counts
    public var scoring: Scoring
    public var keys: [String: KeySpec]

    public init(codeDigits: Int = 4, counts: Counts = Counts(), scoring: Scoring = Scoring(),
                keys: [String: KeySpec] = [:]) {
        self.codeDigits = codeDigits; self.counts = counts; self.scoring = scoring; self.keys = keys
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        codeDigits = try c.decodeIfPresent(Int.self, forKey: .codeDigits) ?? 4
        counts = try c.decodeIfPresent(Counts.self, forKey: .counts) ?? Counts()
        scoring = try c.decodeIfPresent(Scoring.self, forKey: .scoring) ?? Scoring()
        keys = try c.decodeIfPresent([String: KeySpec].self, forKey: .keys) ?? [:]
    }
    private enum CodingKeys: String, CodingKey { case codeDigits, counts, scoring, keys }
}

public struct ExamRecord: Sendable {
    public var studentId: String
    public var name: String
    public var studentClass: String
    public var examCode: String
    public var answers: [String: String]
    public var essayScores: [String: String]
    public var omrReview: [String]

    public init(studentId: String = "", name: String = "", studentClass: String = "",
                examCode: String = "", answers: [String: String] = [:],
                essayScores: [String: String] = [:], omrReview: [String] = []) {
        self.studentId = studentId; self.name = name; self.studentClass = studentClass
        self.examCode = examCode; self.answers = answers
        self.essayScores = essayScores; self.omrReview = omrReview
    }
}

public struct GradeDetail: Codable, Sendable, Equatable {
    public var question: String, part: String, type: String
    public var expected: String, given: String
    public var score: Double, max: Double
}

public struct GradeResult: Codable, Sendable, Equatable {
    public var studentId: String, name: String, studentClass: String, examCode: String
    public var objective: Double, objectiveMax: Double
    public var essayScore: Double, essayMax: Double
    public var total: Double, maxTotal: Double
    public var issues: [String], details: [GradeDetail], status: String
}
