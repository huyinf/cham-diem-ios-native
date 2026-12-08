import Foundation

/// Toa do chuan cua phieu OMR — port truc tiep tu omr/layout.py.
/// Don vi: viewBox SVG 800 x 1130.
public struct PT {
    public let x: Double, y: Double
    public init(_ x: Double, _ y: Double) { self.x = x; self.y = y }
}

public struct BubbleCenter {
    public let part: String, key: String, point: PT
}

public struct Part3Node {
    public let minus: PT, comma: PT
    public let digits: [Int: [Int: PT]]
}

public struct AnswerBubbles {
    public let I: [Int: [String: PT]]
    public let II: [Int: [Int: [String: PT]]]
    public let III: [Int: Part3Node]
}

public enum Layout {
    public static let canonW = 800.0, canonH = 1130.0
    public static let workScale = 2.0
    public static let rBub = 5.5

    static let fidBase = [(42.0, 34.0), (546.0, 34.0), (734.0, 34.0), (42.0, 318.0),
                          (734.0, 308.0), (42.0, 1062.0), (734.0, 1062.0)]
    static let p1Cols = [85.0, 250.0, 415.0, 580.0]
    static let p1Top = 358.0, p2Top = 582.0, p3Top = 720.0
    static let p3ColW = 635.0 / 6.0
    static let subBoxW = 20.5

    public static func isFourDigit(_ code: String) -> Bool {
        code.filter { $0.isNumber }.count >= 4
    }
    public static func sbdGeometry(_ digits: Int) -> (x0: Double, w: Double, cols: Int) {
        digits == 4 ? (528, 15.2, 8) : (576, 15.8, 6)
    }
    public static func codeGeometry(_ digits: Int) -> (x0: Double, w: Double, cols: Int) {
        digits == 4 ? (671, 15.8, 4) : (687, 15.8, 3)
    }

    public static func allFiducials(_ digits: Int) -> [(x: Double, y: Double, s: Double)] {
        var pts = fidBase.map { ($0.0, $0.1, 22.0) }
        if digits == 4 { pts.append((506, 308, 22)) }
        let midX = digits == 4 ? 656.0 : 672.0
        pts += [(midX, 198, 11), (midX, 294, 11)]
        for mx in [231.0, 396.0, 561.0] {
            pts += [(mx, p1Top - 5, 12), (mx, p1Top + 198 - 7, 12)]
            pts += [(mx, p2Top - 5, 12), (mx, p2Top + 112 - 7, 12)]
        }
        for q in 2...6 {
            let qx = 85.0 + Double(q - 1) * p3ColW
            pts += [(qx - 6, p3Top - 13, 11), (qx - 6, p3Top + 312 + 5, 11)]
        }
        return pts
    }

    public static func cornerFiducials() -> [PT] {
        [PT(53, 45), PT(745, 45), PT(53, 1073), PT(745, 1073)]
    }

    public static func digitGrid(_ digits: Int) -> [String: (cols: Int, rows: [Int: [PT]])] {
        let gridY = 107.0, rowH = 19.3
        var out: [String: (cols: Int, rows: [Int: [PT]])] = [:]
        for name in ["sbd", "code"] {
            let g = name == "sbd" ? sbdGeometry(digits) : codeGeometry(digits)
            var rows: [Int: [PT]] = [:]
            for d in 0..<10 {
                let cy = gridY + Double(d) * rowH + rowH / 2
                rows[d] = (0..<g.cols).map { PT(g.x0 + Double($0) * g.w + g.w / 2, cy) }
            }
            out[name] = (g.cols, rows)
        }
        return out
    }

    public static func answerBubbles(_ digits: Int, counts: Counts = Counts()) -> AnswerBubbles {
        let n1 = min(max(1, counts.I), 40), n2 = min(max(1, counts.II), 8), n3 = min(max(1, counts.III), 6)
        var part1: [Int: [String: PT]] = [:]
        for (ci, cx0) in p1Cols.enumerated() {
            for r in 1...10 {
                let q = ci * 10 + r
                if q > n1 { continue }
                let cy = p1Top + 12 + Double(r) * 17.8
                var opts: [String: PT] = [:]
                for (i, opt) in ["A", "B", "C", "D"].enumerated() {
                    opts[opt] = PT(cx0 + 34 + Double(i) * 30, cy)
                }
                part1[q] = opts
            }
        }
        var part2: [Int: [Int: [String: PT]]] = [:]
        for (pi, cx0) in p1Cols.enumerated() {
            let qL = pi * 2 + 1, qR = pi * 2 + 2
            for s in 0..<4 {
                let cy = p2Top + 42 + Double(s) * 18.5
                if qL <= n2 {
                    part2[qL, default: [:]][s + 1] = ["D": PT(cx0 + 31, cy), "S": PT(cx0 + 58, cy)]
                }
                if qR <= n2 {
                    part2[qR, default: [:]][s + 1] = ["D": PT(cx0 + 91, cy), "S": PT(cx0 + 120, cy)]
                }
            }
        }
        var part3: [Int: Part3Node] = [:]
        for q in 1...6 where q <= n3 {
            let qx = 85.0 + Double(q - 1) * p3ColW
            let x0 = qx + 16
            var dg: [Int: [Int: PT]] = [:]
            for col in 0..<4 {
                var row: [Int: PT] = [:]
                for d in 0..<10 { row[d] = PT(x0 + (Double(col) + 0.5) * subBoxW, p3Top + 91 + Double(d) * 21.2) }
                dg[col] = row
            }
            part3[q] = Part3Node(minus: PT(x0 + 0.5 * subBoxW, p3Top + 53),
                                 comma: PT(x0 + 1.5 * subBoxW, p3Top + 71), digits: dg)
        }
        return AnswerBubbles(I: part1, II: part2, III: part3)
    }

    public static func allBubbleCount(_ digits: Int, counts: Counts = Counts()) -> Int {
        allBubbleCenters(digits, counts: counts).count
    }

    public static func allBubbleCenters(_ digits: Int, counts: Counts = Counts()) -> [BubbleCenter] {
        var out: [BubbleCenter] = []
        let g = digitGrid(digits)
        for name in ["sbd", "code"] {
            guard let grid = g[name] else { continue }
            for d in 0..<10 {
                for (c, p) in (grid.rows[d] ?? []).enumerated() {
                    out.append(BubbleCenter(part: name, key: "\(name)-\(c)-\(d)", point: p))
                }
            }
        }
        let ab = answerBubbles(digits, counts: counts)
        for (q, opts) in ab.I { for (opt, p) in opts {
            out.append(BubbleCenter(part: "I", key: "I-\(q)-\(opt)", point: p))
        } }
        for (q, subs) in ab.II { for (s, pair) in subs { for (opt, p) in pair {
            out.append(BubbleCenter(part: "II", key: "II-\(q)-\(s)-\(opt)", point: p))
        } } }
        for (q, node) in ab.III {
            out.append(BubbleCenter(part: "III", key: "III-\(q)-minus", point: node.minus))
            out.append(BubbleCenter(part: "III", key: "III-\(q)-comma", point: node.comma))
            for (col, rows) in node.digits { for (d, p) in rows {
                out.append(BubbleCenter(part: "III", key: "III-\(q)-d\(col)-\(d)", point: p))
            } }
        }
        return out
    }
}
