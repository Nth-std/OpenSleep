import CoreGraphics
import Darwin

// Реальная яркость панели через приватный DisplayServices: гасим подсветку, а не только контент.
// Кэш агента стартует с 0 — значение пользователя читается только если оно было задано через этот же API.
enum Brightness {
    private static var getFn: ((UInt32, UnsafeMutablePointer<Float>) -> Int32)?
    private static var setFn: ((UInt32, Float) -> Int32)?

    private static func load() {
        guard getFn == nil, let h = dlopen("/System/Library/PrivateFrameworks/DisplayServices.framework/DisplayServices", RTLD_LAZY),
              let g = dlsym(h, "DisplayServicesGetBrightness"), let s = dlsym(h, "DisplayServicesSetBrightness") else { return }
        typealias GetT = (UInt32, UnsafeMutablePointer<Float>) -> Int32
        typealias SetT = (UInt32, Float) -> Int32
        getFn = unsafeBitCast(g, to: GetT.self)
        setFn = unsafeBitCast(s, to: SetT.self)
    }

    static func get(_ id: CGDirectDisplayID) -> Float? {
        load()
        guard let f = getFn else { return nil }
        var v: Float = -1
        return f(id, &v) == 0 && v >= 0.0 && v <= 1.0 ? v : nil
    }

    @discardableResult
    static func set(_ id: CGDirectDisplayID, _ v: Float) -> Bool {
        load()
        guard let f = setFn else { return false }
        return f(id, v) == 0
    }
}
