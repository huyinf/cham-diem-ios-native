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

## Hien tai chi co the lam gi?

Duoc (da co code):
- `layout`, `grade`, `report` (CSV) port sang Swift, co unit test.
- Sinh va build app len iOS Simulator (khong can neu co Mac, CI lam thay).

Chua xong (can Mac de lap trinh/lap test):
- `OMRReader.read()` trong `Sources/OMRCore/OMRReader.swift` dang la stub.
  Can port `omr/detect.py` sang **Vision + Core Image** (hoac embed OpenCV iOS framework).
- Day la ly do ban PWA van la san pham chay duoc hom nay; ban native la duong dai han.

## Chay o dau?

### 1. Khong co Mac (trang thai hien tai)
Day code len GitHub -> workflow `.github/workflows/ios.yml` tu chay tren `macos-14`:
```
swift test
xcodegen generate --spec project.yml
xcodebuild ... -sdk iphonesimulator CODE_SIGNING_ALLOWED=NO build
```
Xem ket qua: `gh run list --repo huyinf/cham-diem-ios-native`.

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
