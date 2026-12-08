import SwiftUI
import PhotosUI
import UniformTypeIdentifiers
import CoreGraphics
import OMRCore

struct ContentView: View {
    @State private var config: ExamConfig?
    @State private var results: [GradeResult] = []
    @State private var message = "Chưa có cấu hình. Nạp file cau_hinh_OMR.json để bắt đầu."
    @State private var showImporter = false
    @State private var photoItems: [PhotosPickerItem] = []

    var body: some View {
        NavigationStack {
            List {
                Section("1. Cấu hình") {
                    Button("Chọn file JSON cấu hình") { showImporter = true }
                    if let cfg = config {
                        Text("Đã nạp \(cfg.keys.count) mã đề · \(cfg.codeDigits) chữ số")
                    }
                }
                Section("2. Quét ảnh") {
                    PhotosPicker(selection: $photoItems, maxSelectionCount: 20, matching: .images) {
                        Label("Chọn ảnh phiếu", systemImage: "photo.on.rectangle.angled")
                    }
                    .onChange(of: photoItems) { _ in
                        Task { await scanSelectedPhotos() }
                    }
                    Text(message).font(.footnote).foregroundStyle(.secondary)
                }
                Section("3. Kết quả (\(results.count))") {
                    if results.isEmpty {
                        Text("Chưa có bài nào.").foregroundStyle(.secondary)
                    } else {
                        ForEach(results, id: \.studentId) { r in
                            VStack(alignment: .leading) {
                                Text("\(r.studentId) · mã \(r.examCode)").font(.headline)
                                Text("\(r.total, specifier: "%.2f") / \(r.maxTotal, specifier: "%.2f") · \(r.status)")
                                if !r.issues.isEmpty {
                                    Text(r.issues.joined(separator: " | ")).font(.caption).foregroundStyle(.orange)
                                }
                            }
                        }
                    }
                    Button("Xuất CSV (share sheet)") { exportCSV() }
                        .disabled(results.isEmpty)
                }
            }
            .navigationTitle("Chấm OMR")
        }
        .fileImporter(isPresented: $showImporter, allowedContentTypes: [.json]) { result in
            switch result {
            case .success(let url):
                guard url.startAccessingSecurityScopedResource() else { return }
                defer { url.stopAccessingSecurityScopedResource() }
                do {
                    config = try JSONDecoder().decode(ExamConfig.self, from: Data(contentsOf: url))
                    message = "Đã nạp cấu hình."
                } catch { message = "Lỗi nạp cấu hình: \(error.localizedDescription)" }
            case .failure(let error):
                message = error.localizedDescription
            }
        }
    }

    private func rgba(from data: Data) -> (bytes: [UInt8], w: Int, h: Int)? {
        guard let provider = CGDataProvider(data: data as CFData),
              let cg = CGImage(jpegDataProviderSource: provider, decode: nil,
                               shouldInterpolate: true, intent: .defaultIntent) else { return nil }
        let w = cg.width, h = cg.height
        var bytes = [UInt8](repeating: 0, count: w * h * 4)
        guard let ctx = CGContext(data: &bytes, width: w, height: h, bitsPerComponent: 8,
                                  bytesPerRow: w * 4, space: CGColorSpaceCreateDeviceRGB(),
                                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        ctx.draw(cg, in: CGRect(x: 0, y: 0, width: CGFloat(w), height: CGFloat(h)))
        return (bytes, w, h)
    }

    @MainActor
    private func scanSelectedPhotos() async {
        guard let config = config else {
            message = "Cần nạp cấu hình trước khi chấm."
            return
        }
        var added = 0
        for item in photoItems {
            guard let data = try? await item.loadTransferable(type: Data.self),
                  let image = rgba(from: data) else { continue }
            guard let scan = try? OMRReader().readRGBA(image.bytes, width: image.w, height: image.h,
                                                       codeDigits: config.codeDigits,
                                                       counts: config.counts) else { continue }
            let record = ExamRecord(studentId: scan.sbd, examCode: scan.examCode,
                                    answers: scan.answers, omrReview: scan.review)
            if let graded = try? Grader().grade(record: record, config: config) {
                results.append(graded)
                added += 1
            }
        }
        message = added > 0 ? "Đã chấm \(added) ảnh." : "Không đọc được ảnh nào (kiểm tra 4 ô định vị góc)."
        photoItems = []
    }

    private func exportCSV() {
        let data = ReportExporter.csv(results)
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("Ket_Qua_Cham_Bai_OMR.csv")
        try? data.write(to: url)
        let vc = UIActivityViewController(activityItems: [url], applicationActivities: nil)
        let scene = UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }.first
        scene?.windows.first?.rootViewController?.present(vc, animated: true)
    }
}
