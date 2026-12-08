import Foundation
import CoreGraphics
import OMRCore

print("[PROBE] start")
let args = CommandLine.arguments
guard args.count >= 3 else {
    FileHandle.standardError.write("usage: OMRProbe <config.json> <sheet.jpg>\n".data(using: .utf8)!)
    exit(2)
}

do {
    let cfg = try JSONDecoder().decode(ExamConfig.self,
                                       from: Data(contentsOf: URL(fileURLWithPath: args[1])))
    let imageData = try Data(contentsOf: URL(fileURLWithPath: args[2]))
    guard let provider = CGDataProvider(data: imageData as CFData),
          let image = CGImage(jpegDataProviderSource: provider, decode: nil,
                              shouldInterpolate: true, intent: .defaultIntent) else {
        FileHandle.standardError.write("cannot decode image\n".data(using: .utf8)!)
        exit(3)
    }
    let result = try OMRReader().read(image: image, codeDigits: cfg.codeDigits, counts: cfg.counts)
    print("RESULT sbd=\(result.sbd) code=\(result.examCode) bubbles=\(result.stats.bubbles)")
    print("RESULT thr=\(result.threshold) fid=\(result.fiducials) review=\(result.review.count)")
    print("RESULT answers=\(result.answers)")
    print("RESULT review=\(result.review)")

    let ok = result.sbd == "01234567" && result.examCode == "0101" &&
             result.stats.bubbles == 596 && result.threshold == 24 &&
             result.fiducials == 8 && result.review.isEmpty &&
             result.answers["I-1"] == "A" && result.answers["II-1"] == "ĐSĐS" &&
             result.answers["III-1"] == "1"
    if !ok {
        FileHandle.standardError.write("MISMATCH vs Python reference\n".data(using: .utf8)!)
        exit(1)
    }
    let record = ExamRecord(studentId: result.sbd, examCode: result.examCode,
                            answers: result.answers, omrReview: result.review)
    let graded = try Grader().grade(record: record, config: cfg)
    print("GRADE total=\(graded.total)/\(graded.maxTotal) issues=\(graded.issues.count)")
    exit(graded.total == 21 && graded.issues.isEmpty ? 0 : 1)
} catch {
    FileHandle.standardError.write("ERROR: \(error)\n".data(using: .utf8)!)
    exit(4)
}
