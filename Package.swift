// swift-tools-version:5.9
// 게임 엔진만 묶은 패키지 — Mac 없이(리눅스/CI) `swift test`로 마방진 생성·풀이·판정을 검증한다.
// 앱 타깃은 Mabangjin.xcodeproj가 같은 소스를 직접 컴파일한다.
import PackageDescription

let package = Package(
    name: "MabangjinCore",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [
        .library(name: "MabangjinCore", targets: ["MabangjinCore"]),
    ],
    targets: [
        .target(
            name: "MabangjinCore",
            path: "Mabangjin",
            exclude: ["App", "Views", "Assets.xcassets", "Info.plist", "PrivacyInfo.xcprivacy",
                      "InfoPlist.xcstrings", "Localizable.xcstrings"],
            sources: ["Engine"]
        ),
        .testTarget(
            name: "MabangjinCoreTests",
            dependencies: ["MabangjinCore"],
            path: "Tests/MabangjinCoreTests"
        ),
    ]
)
