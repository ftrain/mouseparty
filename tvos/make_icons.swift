// The Apple TV and iPhone apps' pictures, from the Mac app's icon (packaging/appicon.png): the TV's App Icon
// as layered image stacks (a back of the icon's own purple, the mouse in front, so it tilts as tvOS icons
// do), its Top Shelf images, the iPhone's App Icon (one 1024 px square, the same purple under the mouse),
// and the mouse for each first screen.
//   swift tvos/make_icons.swift   (from the repository's top; writes tvos/MouseParty/Assets.xcassets and
//   tvos/MousePartyPhone/Assets.xcassets)
import AppKit
import CoreGraphics
import Foundation

let top = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
var assets = top.appending(path: "tvos/MouseParty/Assets.xcassets")
guard let icon = NSImage(contentsOf: top.appending(path: "packaging/appicon.png"))?.cgImage(forProposedRect: nil, context: nil, hints: nil) else {
    fatalError("run it from the repository's top: no packaging/appicon.png")
}

func rgb(_ hex: Int) -> CGColor {
    CGColor(red: CGFloat(hex >> 16 & 255) / 255, green: CGFloat(hex >> 8 & 255) / 255, blue: CGFloat(hex & 255) / 255, alpha: 1)
}

func png(_ w: Int, _ h: Int, opaque: Bool, _ draw: (CGContext) -> Void) -> Data {
    let ctx = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                        bitmapInfo: opaque ? CGImageAlphaInfo.noneSkipLast.rawValue : CGImageAlphaInfo.premultipliedLast.rawValue)!
    ctx.interpolationQuality = .high
    draw(ctx)
    let rep = NSBitmapImageRep(cgImage: ctx.makeImage()!)
    return rep.representation(using: .png, properties: [:])!
}

// the icon's own sky (appicon.svg's first gradient), corner to corner
func back(_ ctx: CGContext, _ w: Int, _ h: Int) {
    let g = CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB), colors: [rgb(0x1c1146), rgb(0x4a1670), rgb(0xa8237e)] as CFArray, locations: [0, 0.6, 1])!
    ctx.drawLinearGradient(g, start: CGPoint(x: 0, y: CGFloat(h)), end: CGPoint(x: CGFloat(w), y: 0), options: [])
}

func mouse(_ ctx: CGContext, _ w: Int, _ h: Int, height: CGFloat, x: CGFloat? = nil) {
    let s = CGFloat(h) * height
    ctx.draw(icon, in: CGRect(x: x ?? (CGFloat(w) - s) / 2, y: (CGFloat(h) - s) / 2, width: s, height: s))
}

func write(_ path: String, _ data: Data) {
    let url = assets.appending(path: path)
    try! FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
    try! data.write(to: url)
}

func json(_ path: String, _ object: Any) {
    write(path, try! JSONSerialization.data(withJSONObject: object, options: [.prettyPrinted, .sortedKeys]))
}

let info = ["author": "xcode", "version": 1] as [String: Any]
try? FileManager.default.removeItem(at: assets)
json("Contents.json", ["info": info])

// the App Icon: a stack each for the Home Screen (400x240 @1x, @2x) and the App Store (1280x768)
let brand = "App Icon & Top Shelf Image.brandassets"
for (stack, w, h, scales) in [("App Icon", 400, 240, [1, 2]), ("App Icon - App Store", 1280, 768, [1])] {
    let dir = "\(brand)/\(stack).imagestack"
    json("\(dir)/Contents.json", ["info": info, "layers": [["filename": "Front.imagestacklayer"], ["filename": "Back.imagestacklayer"]]])
    for layer in ["Front", "Back"] {
        let l = "\(dir)/\(layer).imagestacklayer"
        json("\(l)/Contents.json", ["info": info])
        var images: [[String: Any]] = []
        for scale in scales {
            let (pw, ph) = (w * scale, h * scale)
            let file = "\(layer.lowercased())-\(pw)x\(ph).png"
            write("\(l)/Content.imageset/\(file)", layer == "Back"
                ? png(pw, ph, opaque: true) { back($0, pw, ph) }
                : png(pw, ph, opaque: false) { mouse($0, pw, ph, height: 0.78) })
            images.append(["idiom": "tv", "filename": file, "scale": "\(scale)x"])
        }
        json("\(l)/Content.imageset/Contents.json", ["info": info, "images": images])
    }
}

// the Top Shelf images (1920x720, and wide 2320x720, @1x and @2x): the sky, the mouse at the left
var shelves: [[String: Any]] = []
for (name, role, w) in [("Top Shelf Image", "top-shelf-image", 1920), ("Top Shelf Image Wide", "top-shelf-image-wide", 2320)] {
    var images: [[String: Any]] = []
    for scale in [1, 2] {
        let (pw, ph) = (w * scale, 720 * scale)
        let file = "shelf-\(pw)x\(ph).png"
        write("\(brand)/\(name).imageset/\(file)", png(pw, ph, opaque: true) {
            back($0, pw, ph)
            mouse($0, pw, ph, height: 0.7, x: CGFloat(ph) * 0.2)
        })
        images.append(["idiom": "tv", "filename": file, "scale": "\(scale)x"])
    }
    json("\(brand)/\(name).imageset/Contents.json", ["info": info, "images": images])
    shelves.append(["idiom": "tv", "filename": "\(name).imageset", "role": role, "size": w == 1920 ? "1920x720" : "2320x720"])
}
json("\(brand)/Contents.json", ["info": info, "assets": [
    ["idiom": "tv", "filename": "App Icon - App Store.imagestack", "role": "primary-app-icon", "size": "1280x768"],
    ["idiom": "tv", "filename": "App Icon.imagestack", "role": "primary-app-icon", "size": "400x240"],
] + shelves])

// the mouse on the first screen
write("Mouse.imageset/mouse.png", png(440, 440, opaque: false) { mouse($0, 440, 440, height: 1) })
json("Mouse.imageset/Contents.json", ["info": info, "images": [["idiom": "universal", "filename": "mouse.png", "scale": "2x"]]])
print("wrote", assets.path)

// the iPhone's: one opaque square, iOS rounding its corners
assets = top.appending(path: "tvos/MousePartyPhone/Assets.xcassets")
try? FileManager.default.removeItem(at: assets)
json("Contents.json", ["info": info])
write("AppIcon.appiconset/icon.png", png(1024, 1024, opaque: true) { back($0, 1024, 1024); mouse($0, 1024, 1024, height: 1.25) })
json("AppIcon.appiconset/Contents.json", ["info": info, "images": [["idiom": "universal", "platform": "ios", "size": "1024x1024", "filename": "icon.png"]]])
write("Mouse.imageset/mouse.png", png(360, 360, opaque: false) { mouse($0, 360, 360, height: 1) })
json("Mouse.imageset/Contents.json", ["info": info, "images": [["idiom": "universal", "filename": "mouse.png", "scale": "3x"]]])
print("wrote", assets.path)
