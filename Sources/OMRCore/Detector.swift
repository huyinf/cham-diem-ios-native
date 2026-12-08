import Foundation
import CoreGraphics
import ImageIO

/// Port cua omr/detect.py bang Swift thuan (khong can OpenCV).
/// Anh duoc doc tu CGImage, xu ly tren [UInt8] RGBA, warp bang homography tu tinh.
enum Detector {
    static let workScale = 2.0
    static let canonW = 800, canonH = 1130
    static let rBub = 5.5
    static let minAbsolute = 24.0
    static let colorSatMax = 70
    static let faintRatio = 0.58
    static let maxSide = 2400

    struct Quality {
        var sharpness: Double = 0, brightness: Double = 0
        var fiducials: Int = 0, cornerRatio: Double = 0
    }

    static func read(_ image: CGImage, codeDigits: Int = 4, counts: Counts = Counts()) throws -> RawScanResult {
        let prepared = try prepare(image)
        print("[DET] prepared", prepared.width, prepared.height)
        let gray = prepared.gray
        let w = prepared.width, h = prepared.height
        let quality = measureQuality(gray, w: w, h: h)
        print("[DET] quality", quality.sharpness, quality.brightness)

        let centers = findFiducials(gray, w: w, h: h)
        print("[DET] fiducials", centers.count)
        guard centers.count >= 4 else {
            return RawScanResult(review: ["Không tìm thấy đủ 4 ô định vị góc (tìm thấy \(centers.count))."],
                                 sharpness: quality.sharpness, brightness: quality.brightness,
                                 fiducials: centers.count)
        }
        let sums = centers.map { $0.0 + $0.1 }
        let diffs = centers.map { $0.1 - $0.0 }
        let tl = centers[sums.enumerated().min { $0.element < $1.element }!.offset]
        let tr = centers[diffs.enumerated().min { $0.element < $1.element }!.offset]
        let bl = centers[diffs.enumerated().max { $0.element < $1.element }!.offset]
        let br = centers[sums.enumerated().max { $0.element < $1.element }!.offset]
        let dTop = dist(tl.0, tl.1, tr.0, tr.1)
        let dLeft = dist(tl.0, tl.1, bl.0, bl.1)
        guard dTop >= 20, dLeft >= 20 else {
            return RawScanResult(review: ["Các ô định vị quá gần nhau; ảnh không phải phiếu OMR hợp lệ."],
                                 sharpness: quality.sharpness, brightness: quality.brightness,
                                 fiducials: centers.count)
        }
        let ratio = dLeft / dTop
        guard ratio >= 1.15 && ratio <= 1.75 else {
            return RawScanResult(review: ["Tỷ lệ phiếu không hợp lệ (\(String(format: "%.2f", ratio)))."],
                                 sharpness: quality.sharpness, brightness: quality.brightness,
                                 fiducials: centers.count, cornerRatio: ratio)
        }

        let corners = Layout.cornerFiducials()
        let dst = [corners[0], corners[1], corners[3], corners[2]].map {
            ($0.x * workScale, $0.y * workScale)
        }
        let src = [tl, tr, br, bl]
        let warp = warpBilinear(rgba: prepared.rgba, width: w, height: h,
                                from: src, to: dst,
                                outW: Int(Double(canonW) * workScale),
                                outH: Int(Double(canonH) * workScale))
        print("[DET] warped", warp.width, warp.height)

        let ink = measureInk(warp.rgba, width: warp.width, height: warp.height,
                             codeDigits: codeDigits, counts: counts)
        print("[DET] ink", ink.thr, ink.scores.count)
        var decoded = decode(ink.scores, thr: ink.thr, codeDigits: codeDigits,
                             counts: counts, expectedCode: nil)
        var review = decoded.review
        if quality.sharpness < 35 { review.append("Ảnh hơi mờ (độ nét \(Int(quality.sharpness))) - nên kiểm tra lại") }
        if quality.brightness < 120 { review.append("Ảnh tối (độ sáng \(Int(quality.brightness))) - nên chụp lại") }
        decoded.review = review

        var q = quality
        q.fiducials = centers.count
        q.cornerRatio = ratio
        return RawScanResult(sbd: decoded.sbd, examCode: decoded.examCode,
                             answers: decoded.answers, review: review,
                             sharpness: q.sharpness, brightness: q.brightness,
                             fiducials: q.fiducials, cornerRatio: q.cornerRatio,
                             threshold: ink.thr, stats: InkStats(
                                min: ink.minVal, max: ink.maxVal, mean: ink.meanVal,
                                bubbles: ink.scores.count))
    }

    // MARK: - image prep

    private struct Prepared { let rgba: [UInt8]; let gray: [UInt8]; let width: Int; let height: Int }

    private static func prepare(_ image: CGImage) throws -> Prepared {
        var cg = image
        if max(image.width, image.height) > maxSide {
            let scale = Double(maxSide) / Double(max(image.width, image.height))
            let w = Int((Double(image.width) * scale).rounded())
            let h = Int((Double(image.height) * scale).rounded())
            guard let ctx = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8,
                                      bytesPerRow: w * 4, space: CGColorSpaceCreateDeviceRGB(),
                                      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else {
                throw DetectorError.badImage
            }
            ctx.interpolationQuality = .high
            ctx.draw(image, in: CGRect(x: 0, y: 0, width: CGFloat(w), height: CGFloat(h)))
            guard let scaled = ctx.makeImage() else { throw DetectorError.badImage }
            cg = scaled
        }
        let w = cg.width, h = cg.height
        var rgba = [UInt8](repeating: 0, count: w * h * 4)
        guard let ctx = CGContext(data: &rgba, width: w, height: h, bitsPerComponent: 8,
                                  bytesPerRow: w * 4, space: CGColorSpaceCreateDeviceRGB(),
                                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else {
            throw DetectorError.badImage
        }
        ctx.draw(cg, in: CGRect(x: 0, y: 0, width: CGFloat(w), height: CGFloat(h)))
        var gray = [UInt8](repeating: 0, count: w * h)
        for i in 0..<(w * h) {
            let r = Double(rgba[i * 4]), g = Double(rgba[i * 4 + 1]), b = Double(rgba[i * 4 + 2])
            gray[i] = UInt8((0.299 * r + 0.587 * g + 0.114 * b).rounded())
        }
        return Prepared(rgba: rgba, gray: gray, width: w, height: h)
    }

    private static func measureQuality(_ gray: [UInt8], w: Int, h: Int) -> Quality {
        var sumLap = 0.0, sumSq = 0.0, n = 0
        if w > 2 && h > 2 {
            for y in 1..<(h - 1) {
                for x in 1..<(w - 1) {
                    let i = y * w + x
                    let lap = Double(gray[i - w]) + Double(gray[i + w]) +
                              Double(gray[i - 1]) + Double(gray[i + 1]) - 4 * Double(gray[i])
                    sumLap += lap; sumSq += lap * lap; n += 1
                }
            }
        }
        let variance = n > 0 ? sumSq / Double(n) - pow(sumLap / Double(n), 2) : 0
        let brightness = gray.isEmpty ? 0 : Double(gray.reduce(0, +)) / Double(gray.count)
        return Quality(sharpness: variance, brightness: brightness)
    }

    // MARK: - fiducials

    private static func findFiducials(_ gray: [UInt8], w: Int, h: Int) -> [(Double, Double)] {
        var visited = [Bool](repeating: false, count: w * h)
        var candidates: [(area: Int, x: Double, y: Double)] = []
        var stack: [Int] = []
        for start in 0..<(w * h) where !visited[start] && gray[start] <= 95 {
            stack.removeAll(keepingCapacity: true)
            stack.append(start)
            visited[start] = true
            var count = 0, minX = w, maxX = 0, minY = h, maxY = 0
            while let idx = stack.popLast() {
                let y = idx / w, x = idx % w
                count += 1
                if x < minX { minX = x }; if x > maxX { maxX = x }
                if y < minY { minY = y }; if y > maxY { maxY = y }
                if x > 0 { let n = idx - 1; if !visited[n] && gray[n] <= 95 { visited[n] = true; stack.append(n) } }
                if x < w - 1 { let n = idx + 1; if !visited[n] && gray[n] <= 95 { visited[n] = true; stack.append(n) } }
                if y > 0 { let n = idx - w; if !visited[n] && gray[n] <= 95 { visited[n] = true; stack.append(n) } }
                if y < h - 1 { let n = idx + w; if !visited[n] && gray[n] <= 95 { visited[n] = true; stack.append(n) } }
            }
            let rw = maxX - minX + 1, rh = maxY - minY + 1
            let ratio = Double(rw) / Double(rh)
            guard count >= 40, rw >= 6, rh >= 6, ratio >= 0.65, ratio <= 1.55,
                  Double(count) / Double(rw * rh) >= 0.55 else { continue }
            candidates.append((area: count, x: Double(minX) + Double(rw) / 2,
                               y: Double(minY) + Double(rh) / 2))
        }
        guard let amax = candidates.map({ $0.area }).max() else { return [] }
        return candidates.filter { Double($0.area) >= Double(amax) * 0.42 }
                         .map { ($0.x, $0.y) }
    }

    private static func dist(_ x1: Double, _ y1: Double, _ x2: Double, _ y2: Double) -> Double {
        hypot(x1 - x2, y1 - y2)
    }

    // MARK: - homography + warp

    private static func homography(from src: [(Double, Double)], to dst: [(Double, Double)]) -> [Double] {
        var a = [[Double]](repeating: [Double](repeating: 0, count: 8), count: 8)
        var b = [Double](repeating: 0, count: 8)
        for i in 0..<4 {
            let u = src[i].0, v = src[i].1, X = dst[i].0, Y = dst[i].1
            a[i * 2][0] = u; a[i * 2][1] = v; a[i * 2][2] = 1
            a[i * 2][6] = -u * X; a[i * 2][7] = -v * X; b[i * 2] = X
            a[i * 2 + 1][3] = u; a[i * 2 + 1][4] = v; a[i * 2 + 1][5] = 1
            a[i * 2 + 1][6] = -u * Y; a[i * 2 + 1][7] = -v * Y; b[i * 2 + 1] = Y
        }
        let s = solveLinear(a, b) ?? [1, 0, 0, 0, 1, 0, 0, 0]
        return [s[0], s[1], s[2], s[3], s[4], s[5], s[6], s[7], 1]
    }

    private static func solveLinear(_ a: [[Double]], _ b: [Double]) -> [Double]? {
        var m = a
        var v = b
        let n = v.count
        for col in 0..<n {
            var pivot = col
            for r in (col + 1)..<n where abs(m[r][col]) > abs(m[pivot][col]) { pivot = r }
            if abs(m[pivot][col]) < 1e-12 { return nil }
            if pivot != col { m.swapAt(pivot, col); v.swapAt(pivot, col) }
            let div = m[col][col]
            for c in col..<n { m[col][c] /= div }
            v[col] /= div
            for r in 0..<n where r != col {
                let f = m[r][col]
                if f == 0 { continue }
                for c in col..<n { m[r][c] -= f * m[col][c] }
                v[r] -= f * v[col]
            }
        }
        return v
    }

    private static func warpBilinear(rgba: [UInt8], width: Int, height: Int,
                                     from src: [(Double, Double)], to dst: [(Double, Double)],
                                     outW: Int, outH: Int) -> (rgba: [UInt8], width: Int, height: Int) {
        let hInv = homography(from: dst, to: src)
        var out = [UInt8](repeating: 255, count: outW * outH * 4)
        for y in 0..<outH {
            let dy = Double(y), ny = hInv[6] * dy + hInv[7] + 1
            let base = y * outW * 4
            for x in 0..<outW {
                let dx = Double(x)
                let den = hInv[6] * dx + ny
                if abs(den) < 1e-9 { continue }
                let sx = (hInv[0] * dx + hInv[1] * dy + hInv[2]) / den
                let sy = (hInv[3] * dx + hInv[4] * dy + hInv[5]) / den
                let x0 = Int(floor(sx)), y0 = Int(floor(sy))
                guard x0 >= 0, y0 >= 0, x0 + 1 < width, y0 + 1 < height else { continue }
                let fx = sx - Double(x0), fy = sy - Double(y0)
                let i00 = (y0 * width + x0) * 4
                let i10 = i00 + 4
                let i01 = i00 + width * 4
                let i11 = i01 + 4
                let o = base + x * 4
                for c in 0..<3 {
                    let a = Double(rgba[i00 + c]) * (1 - fx) + Double(rgba[i10 + c]) * fx
                    let b = Double(rgba[i01 + c]) * (1 - fx) + Double(rgba[i11 + c]) * fx
                    out[o + c] = UInt8((a * (1 - fy) + b * fy).rounded())
                }
                out[o + 3] = 255
            }
        }
        return (out, outW, outH)
    }

    // MARK: - ink

    struct Ink {
        let scores: [String: Double], thr: Double
        let minVal: Double, maxVal: Double, meanVal: Double
    }

    private static func measureInk(_ rgba: [UInt8], width: Int, height: Int,
                                   codeDigits: Int, counts: Counts) -> Ink {
        let n = width * height
        var dark = [Double](repeating: 0, count: n)
        for i in 0..<n {
            let r = Double(rgba[i * 4]), g = Double(rgba[i * 4 + 1]), b = Double(rgba[i * 4 + 2])
            let mx = max(r, g, b), mn = min(r, g, b)
            let sat = mx > 0 ? (mx - mn) / mx * 255 : 0
            if sat >= Double(colorSatMax) { continue }
            let gray = 0.299 * r + 0.587 * g + 0.114 * b
            dark[i] = 255 - gray
        }
        let rIn = max(3, Int((rBub * 0.72 * workScale).rounded(.towardZero)))
        let rMid = max(rIn + 2, Int((rBub * 1.18 * workScale).rounded(.towardZero)))
        let rOut = max(rMid + 2, Int((rBub * 1.62 * workScale).rounded(.towardZero)))
        var inside: [(Int, Int)] = [], ring: [(Int, Int)] = []
        for dy in -rOut...rOut {
            for dx in -rOut...rOut {
                let d2 = dx * dx + dy * dy
                if d2 <= rIn * rIn { inside.append((dy, dx)) }
                if d2 >= rMid * rMid && d2 <= rOut * rOut { ring.append((dy, dx)) }
            }
        }
        var scores: [String: Double] = [:]
        var vals: [Double] = []
        for bubble in Layout.allBubbleCenters(codeDigits, counts: counts) {
            let cx = pyRound(bubble.point.x * workScale)
            let cy = pyRound(bubble.point.y * workScale)
            guard cx - rOut >= 0, cy - rOut >= 0, cx + rOut < width, cy + rOut < height else { continue }
            var sumIn = 0.0, sumBg = 0.0
            for (dy, dx) in inside { sumIn += dark[(cy + dy) * width + cx + dx] }
            for (dy, dx) in ring { sumBg += dark[(cy + dy) * width + cx + dx] }
            let v = max(0, sumIn / Double(inside.count) - sumBg / Double(ring.count))
            scores[bubble.key] = pyRound2(v)
            vals.append(v)
        }
        guard !vals.isEmpty else { return Ink(scores: [:], thr: 0, minVal: 0, maxVal: 0, meanVal: 0) }
        let u8 = vals.map { UInt8(truncatingIfNeeded: Int($0)) }
        var thr = Double(otsu(u8))
        thr = max(thr, minAbsolute)
        let mx = vals.max()!
        if mx > 0 { thr = min(thr, mx * 0.72) }
        return Ink(scores: scores, thr: thr,
                   minVal: pyRound2(vals.min()!), maxVal: pyRound2(mx),
                   meanVal: pyRound2(vals.reduce(0, +) / Double(vals.count)))
    }

    private static func otsu(_ values: [UInt8]) -> Int {
        var hist = [Int](repeating: 0, count: 256)
        for v in values { hist[Int(v)] += 1 }
        let total = values.count
        var sumAll = 0.0
        for t in 0..<256 { sumAll += Double(t * hist[t]) }
        var wB = 0.0, sumB = 0.0, best = -1.0, bestT = 0
        for t in 0..<256 {
            wB += Double(hist[t])
            if wB == 0 { continue }
            let wF = Double(total) - wB
            if wF == 0 { break }
            sumB += Double(t * hist[t])
            let mB = sumB / wB, mF = (sumAll - sumB) / wF
            let between = wB * wF * (mB - mF) * (mB - mF)
            if between > best { best = between; bestT = t }
        }
        return bestT
    }

    private static func pyRound(_ v: Double) -> Int {
        let f = floor(v), d = v - f
        if d > 0.5 { return Int(f) + 1 }
        if d < 0.5 { return Int(f) }
        return Int(f) % 2 == 0 ? Int(f) : Int(f) + 1
    }
    private static func pyRound2(_ v: Double) -> Double { Double(pyRound(v * 100)) / 100 }

    // MARK: - decode

    private struct Decoded {
        var sbd = "", examCode = "", answers: [String: String] = [:], review: [String] = []
    }

    private static func pick(_ scores: [String: Double], _ thr: Double,
                             _ keys: [String], _ label: String) -> (String?, String?) {
        let marked = keys.filter { (scores[$0] ?? -1) >= thr }
        let faint = keys.filter { let v = scores[$0] ?? -1; return v >= faintRatio * thr && v < thr }
        if marked.count == 1 { return (marked[0], nil) }
        if marked.count > 1 {
            let names = marked.map { $0.split(separator: "-").last.map(String.init) ?? "" }.joined(separator: ", ")
            return (nil, "Tô nhiều ô (\(names)) ở \(label)")
        }
        if !faint.isEmpty { return (nil, "Tô mờ/không rõ ở \(label)") }
        return (nil, nil)
    }

    private static func decode(_ scores: [String: Double], thr: Double, codeDigits: Int,
                               counts: Counts, expectedCode: String?) -> Decoded {
        var out = Decoded()
        let grid = Layout.digitGrid(codeDigits)
        var values: [String: String] = [:]
        for name in ["sbd", "code"] {
            guard let g = grid[name] else { continue }
            var value = "", bad: [String] = []
            for c in 0..<g.cols {
                let keys = (0..<10).map { "\(name)-\(c)-\($0)" }
                let (v, why) = pick(scores, thr, keys, "cột \(c + 1) \(name)")
                if let why = why { bad.append("\(name) cột \(c + 1): \(why)") }
                value += v.map { String($0.split(separator: "-").last!) } ?? " "
            }
            values[name] = value
            if !bad.isEmpty || value.trimmingCharacters(in: .whitespaces).isEmpty {
                out.review.append(bad.isEmpty ? "Thiếu thông tin \(name)" : bad.joined(separator: "; "))
            }
        }
        out.sbd = values["sbd"] ?? ""
        out.examCode = (values["code"] ?? "").replacingOccurrences(of: " ", with: "")
        if let expected = expectedCode, !out.examCode.isEmpty,
           out.examCode.padding(toLength: expected.count, withPad: "0", startingAt: 0) != expected {
            out.review.append("Mã đề đọc được (\(out.examCode)) khác mã đề mong đợi (\(expected))")
        }
        if out.examCode.count != codeDigits {
            out.review.append("Mã đề đọc được '\(out.examCode)' chưa đủ \(codeDigits) chữ số")
        }
        let ab = Layout.answerBubbles(codeDigits, counts: counts)
        for q in ab.I.keys.sorted() {
            let keys = ["A", "B", "C", "D"].map { "I-\(q)-\($0)" }
            let (v, why) = pick(scores, thr, keys, "câu I-\(q)")
            if let why = why { out.review.append(why) }
            if let v = v { out.answers["I-\(q)"] = String(v.split(separator: "-").last!) }
            else if why == nil { out.review.append("Bỏ trống câu I-\(q)") }
        }
        for q in ab.II.keys.sorted() {
            var chars = ""
            var flag: String?
            for s in (ab.II[q] ?? [:]).keys.sorted() {
                let (v, why) = pick(scores, thr, ["II-\(q)-\(s)-D", "II-\(q)-\(s)-S"], "câu II-\(q) ý \(s)")
                if let why = why { flag = why }
                chars.append(v == nil ? " " : (v!.hasSuffix("-D") ? "Đ" : "S"))
            }
            out.answers["II-\(q)"] = chars
            if let flag = flag { out.review.append(flag) }
            if chars.trimmingCharacters(in: .whitespaces).isEmpty { out.review.append("Bỏ trống câu II-\(q)") }
        }
        for q in ab.III.keys.sorted() {
            guard let node = ab.III[q] else { continue }
            var result = ""
            let (minus, w1) = pick(scores, thr, ["III-\(q)-minus"], "câu III-\(q) dấu trừ")
            let (comma, w2) = pick(scores, thr, ["III-\(q)-comma"], "câu III-\(q) dấu phẩy")
            if w1 != nil || w2 != nil { out.review.append([w1, w2].compactMap { $0 }.joined(separator: " ")) }
            if minus != nil { result += "-" }
            var digits = ""
            for col in 0..<4 {
                let keys = (0..<10).map { "III-\(q)-d\(col)-\($0)" }
                let (v, why) = pick(scores, thr, keys, "câu III-\(q) chữ số \(col + 1)")
                if let why = why { out.review.append(why) }
                digits += v.map { String($0.split(separator: "-").last!) } ?? ""
            }
            var body = digits
            if comma != nil && !body.isEmpty { body = String(body.first!) + "," + String(body.dropFirst()) }
            out.answers["III-\(q)"] = result + body
            if body.isEmpty { out.review.append("Bỏ trống câu III-\(q)") }
        }
        return out
    }
}

enum DetectorError: Error { case badImage }
