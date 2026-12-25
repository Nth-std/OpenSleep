import CoreGraphics
import Darwin

// Реальная яркость панели через приватный DisplayServices: гасим подсветку, а не только контент.
// Кэш агента стартует с 0 — значение пользователя читается только если оно было задано через этот же API.
// ВАЖНО: без static-состояния и optional-кортежей — Swift-кодогенерация в таких связках
// ставит brk-ловушку на успешный путь (креши 1.7.0/1.7.1).
enum Brightness {
    private static let path = "/System/Library/PrivateFrameworks/DisplayServices.framework/DisplayServices"
    private typealias GetT = @convention(c) (UInt32, UnsafeMutablePointer<Float>) -> Int32
    private typealias SetT = @convention(c) (UInt32, Float) -> Int32

    private static func callGet(_ id: UInt32) -> Float? {
        guard let h = dlopen(path, RTLD_LAZY), let g = dlsym(h, "DisplayServicesGetBrightness") else { return nil }
        var v: Float = -1
        return unsafeBitCast(g, to: GetT.self)(id, &v) == 0 && v >= 0.0 && v <= 1.0 ? v : nil
    }

    private static func callSet(_ id: UInt32, _ val: Float) -> Bool {
        guard let h = dlopen(path, RTLD_LAZY), let s = dlsym(h, "DisplayServicesSetBrightness") else { return false }
        return unsafeBitCast(s, to: SetT.self)(id, val) == 0
    }

    static func get(_ id: CGDirectDisplayID) -> Float? {
        callGet(id)
    }

    @discardableResult
    static func set(_ id: CGDirectDisplayID, _ v: Float) -> Bool {
        callSet(id, v)
    }
}
