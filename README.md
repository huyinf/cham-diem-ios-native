# Native iOS toolchain (SwiftUI) — developer setup

Day la phan **native iOS thật**, khong phai PWA. Duoc tach rieng de khong lam roi
ban PWA dang chay (ban PWA o `../app/` va da deploy).

## Nhung gi da setup

| Thanh phan | File | Muc dich |
|---|---|---|
| Swift Package `OMRCore` | `Package.swift`, `Sources/OMRCore/` | Lõi logic dat trung lap (layout, cham diem, export), chay duoc tren iOS/macOS |
| XCTest | `Tests/OMRCoreTests/` | Kiem thu voi cung `exam_config.json` ma ban Python dung |
| Xcode project (sinh) | `project.yml` + XcodeGen | Sinh `ChamOMR.xcodeproj` tu YAML, khong can commit file `.xcodeproj` |
| App SwiftUI | `App/ChamOMR/` | UI: nap config, chon anh, danh sach ket qua, xuat CSV qua share sheet |
| CI macOS | `.github/workflows/ios.yml` | Chay `swift test` + build simulator tren **GitHub Actions macOS runner** |

## Trang thai detector native (da port xong)

`Sources/OMRCore/Detector.swift` da port toan bo `omr/detect.py` bang Swift thuan:
tim 8 o dinh vi bang connected-component, homography tu tinh, warp bilinear,
Otsu, decode A/B/C/D, Đ/S, short-answer va cac canh bao "khong cham khi khong chac".

`testNativeDetectorMatchesPythonReference` chay trong GitHub Actions da **PASS**,
so sanh truc tiep voi ket qua goc cua Python:

```
sbd=01234567  code=0101  fiducials=8  bubbles=596  threshold=24
answers I-1=A, II-1=ĐSĐS, III-1=1  review=[]  -> grade 21/21
```

Luon test bang `sample.rgba` (RGBA thuan) de tranh ImageIO/CoreGraphics trong XCTest
(da gay trap tren GitHub macOS runner).

## Trang thai that cua toolchain (da chay that tren GitHub Actions)

Repo: https://github.com/huyinf/cham-diem-ios-native

Workflow `.github/workflows/ios.yml` (macos-15, free cho repo public) **dang PASS ca 2 job**:

| Job | Ket qua |
|---|---|
| XCTest (OMRCore) | ✅ 5/5 test, so o = 596 (4 chu so), diem 21/21, CSV co BOM |
| Build simulator + unsigned IPA | ✅ xcodegen → xcodebuild simulator → build device → zip IPA → upload artifact |

Artifact: `ChamOMR-unsigned.ipa` (~110 KB) — da tai ve `../releases/ChamOMR-unsigned.ipa`.
Day **khong phai** app hoan chinh: `OMRReader.read()` van la stub (chua port detect.py).

### Giới hạn không thể bỏ qua

- **Không có Mac/iPhone/billing** → bạn không thể tự chạy app trên thiết bị thật; chỉ CI build được, còn test trên máy thật phải nhờ người dùng cuối.
- IPA **unsigned** không cài trực tiếp được. Để cài lên iPhone thật cần: Apple ID (miễn phí) + **Sideloadly** trên Windows/Mac;(chứng chỉ free hết hạn sau 7 ngày, phải ký lại).
- Không có đường nào "cài file như APK, không Apple ID, không Mac" trên iOS — Apple không cho phép.

### Chưa xong (cần Mac để port/test)
- `OMRReader.read()` → port `omr/detect.py` sang Vision + Core Image (hoặc OpenCV iOS XCFramework).
- Khi port xong, so sánh kết quả với `../tests/fixtures/expected.json`.

## Chay o dau?

### 1. Khong co Mac (trang thai hien tai)
Day code len GitHub -> workflow `.github/workflows/ios.yml` tu chay tren **GitHub Actions macOS runner** (`macos-15`).

Luong cho developer khong co Mac:
```powershell
cd cham-diem-ios\native
# sua Swift / project.yml
git add -A; git commit -m "..." ; git push
gh run list --repo huyinf/cham-diem-ios-native
gh run watch <run-id> --repo huyinf/cham-diem-ios-native
gh run download <run-id> -n ChamOMR-unsigned-ipa
```
CI chay: `swift test`, `xcodegen generate`, build simulator, build device, dong goi IPA.

Luu y: `macos-14` da bi GitHub retire ngay 2/11/2026; workflow da dung `macos-15`.

### 2. Co Mac (khi ban them Mac / cloud Mac)
```bash
brew install xcodegen
xcodegen generate --spec project.yml
open ChamOMR.xcodeproj
# chon Simulator -> Run; chon iPhone that -> sign bang Apple ID free -> 7 ngay
swift test
```

### 3. Cai len iPhone that (khong App Store)
- Can Mac + Xcode (hoac Windows + **Sideloadly** voi Apple ID free).
- Free personal team: cert **7 ngay**, phai ky lai.
- Khong co cach nao cai IPA ma khong co Apple signing — day la luat cua iOS.

## Mac dinh khi port detect.swift
1. `VNDetectContoursRequest` -> tim 4 o vuong dinh vi lon nhat.
2. `CIPerspectiveCorrection` (hoac OpenCV iOS XCFramework) -> warp ve 1600x2260.
3. Otsu bang histogram 256 bin (trung dung voi `MIN_ABSOLUTE=24`).
4. Doc o theo `Layout.allBubbleCenters`; moi o mo/doi -> `review`, khong doan.
5. So sanh ket qua voi `../tests/fixtures/expected.json` de dam bao khong lech.
