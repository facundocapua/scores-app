import CoreGraphics
import Foundation
import ImageIO
import Testing
@testable import Porotos

@MainActor
struct TestModeStoreTests {
    private func store(on: Bool) -> TestModeStore {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("tm-\(UUID().uuidString)")
        return TestModeStore(folder: folder, isEnabled: { on })
    }

    private func image(width: Int = 640, height: Int = 480) -> CGImage {
        let context = CGContext(
            data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        )!
        context.setFillColor(CGColor(red: 0.8, green: 0.6, blue: 0.2, alpha: 1))
        context.fill(CGRect(x: 0, y: 0, width: width, height: height))
        return context.makeImage()!
    }

    @Test func savesPhotoAtNativeResolutionWhenOn() throws {
        let store = store(on: true)
        let stem = try #require(store.savePhoto(image(), field: "Burako 1"))
        let data = try Data(contentsOf: store.folder.appendingPathComponent(stem + ".jpg"))
        let source = try #require(CGImageSourceCreateWithData(data as CFData, nil))
        let props = try #require(CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any])
        #expect(props[kCGImagePropertyPixelWidth] as? Int == 640)
        #expect(props[kCGImagePropertyPixelHeight] as? Int == 480)
        #expect(store.photoCount() == 1)
    }

    @Test func savesNothingWhenOff() {
        let store = store(on: false)
        #expect(store.savePhoto(image(), field: "x") == nil)
        #expect(!FileManager.default.fileExists(atPath: store.folder.path))
    }

    @Test func modelSavesOnShotEvenIfNothingIsFound() async {
        let store = store(on: true)
        let model = TileCounterModel(fieldTitle: "Mazo", store: store)
        await model.addShot(FrozenFrame(image: image()))
        let extensions = store.files().map(\.pathExtension)
        #expect(extensions.contains("jpg"))
        #expect(extensions.contains("json"))
    }

    @Test func modelReadsTheSwitchLive() async {
        let flag = Flag()
        let store = TestModeStore(
            folder: FileManager.default.temporaryDirectory.appendingPathComponent("tm-\(UUID().uuidString)"),
            isEnabled: { flag.on }
        )
        let model = TileCounterModel(fieldTitle: "Mazo", store: store)
        flag.on = true
        await model.addShot(FrozenFrame(image: image()))
        #expect(store.photoCount() == 1)
    }

    @Test func photoOnlySavesWithoutReading() async {
        let store = store(on: true)
        let model = TileCounterModel(fieldTitle: "Mazo", store: store)
        let total = await model.savePhotoOnly(FrozenFrame(image: image()))
        #expect(total == 1)
        #expect(store.files().map(\.pathExtension) == ["jpg"])
    }
}

private final class Flag: @unchecked Sendable {
    var on = false
}
