import AppKit
import CoreImage

let url = URL(fileURLWithPath: "/Users/EstefanTyun/Downloads/IMG_4902.JPG")
guard let ci = CIImage(contentsOf: url) else { print("LOAD FAIL"); exit(1) }

func filter(_ name: String, _ params: [String: Any]) -> CIFilter? {
    CIFilter(name: name, parameters: params)
}

let gray = filter("CIColorControls", [kCIInputImageKey: ci, "inputSaturation": 0])!.outputImage!

let white = filter("CIConstantColorGenerator", ["inputColor": CIColor(red: 1, green: 1, blue: 1)])!.outputImage!
let clear = filter("CIConstantColorGenerator", ["inputColor": CIColor.clear])!.outputImage!
let blended = filter("CIBlendWithMask", [kCIInputImageKey: white,
                                         "inputBackgroundImage": clear,
                                         kCIInputMaskImageKey: gray])!.outputImage!

let scale = 128.0 / max(ci.extent.width, ci.extent.height)
let scaled = blended.transformed(by: CGAffineTransform(scaleX: scale, y: scale))
let cropped = scaled.cropped(to: CGRect(x: 28, y: 28, width: 72, height: 72))

let cg = CIContext().createCGImage(cropped, from: cropped.extent)
    ?? CIContext().createCGImage(cropped, from: CGRect(x: 0, y: 0, width: 128, height: 128))!
let rep = NSBitmapImageRep(cgImage: cg)
try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: "menubar_moon.png"))
print("OK \(rep.pixelsWide)x\(rep.pixelsHigh)")
