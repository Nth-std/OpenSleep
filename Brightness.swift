import CoreGraphics
import Darwin

// Реальная яркость панели через приватный DisplayServices: гасим подсветку, а не только контент.
// Кэш агента стартует с 0 — значение пользователя читается только если оно было задано через этот же API.
// Символы резолвим на каждый вызов: static-состояние + фоновые очереди = гонка инициализации (креш 1.7.0).
enum Brightness {
    private static func syms() -> (get: (UInt32, UnsafeMutablePointer<Float>) -> Int32, set: (UInt32, Float) -> Int32)? {
        typealias GetT = (UInt32, UnsafeMutablePointer<Float>) -> Int32
        typealias SetT = (UInt32, Float) -> Int32
        guard let h = dlopen("/System/Library/PrivateFrameworks/DisplayServices.framework/DisplayServices", RTLD_LAZY),
              let g = dlsym(h, "DisplayServicesGetBrightness"), let s = dlsym(h, "DisplayServicesSetBrightness") else { return nil }
        return (unsafeBitCast(g, to: GetT.self), unsafeBitCast(s, to: SetT.self))
    }

    static func get(_ id: CGDirectDisplayID) -> Float? {
        guard let f = syms()?.get else { return nil }
        var v: Float = -1
        return f(id, &v) == 0 && v >= 0.0 && v <= 1.0 ? v : nil
    }

    @discardableResult
    static func set(_ id: CGDirectDisplayID, _ v: Float) -> Bool {
        guard let f = syms()?.set else { return false }
        return f(id, v) == 0
    }
}
