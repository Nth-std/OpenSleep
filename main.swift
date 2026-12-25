import SwiftUI
import CoreGraphics

@discardableResult
func L(_ key: String) -> String { NSLocalizedString(key, comment: "") }

func shell(_ command: String, admin: Bool = false) -> String? {
    let esc = command.replacingOccurrences(of: "\\", with: "\\\\")
        .replacingOccurrences(of: "\"", with: "\\\"")
    let p = Process()
    p.executableURL = URL(fileURLWithPath: "/usr/bin/osascript")
    p.arguments = ["-e", admin
        ? "do shell script \"\(esc)\" with administrator privileges"
        : "do shell script \"\(esc)\""]
    let pipe = Pipe()
    p.standardOutput = pipe
    p.standardError = pipe
    do { try p.run() } catch { return nil }
    let data = pipe.fileHandleForReading.readDataToEndOfFile()
    p.waitUntilExit()
    return p.terminationStatus == 0 ? String(data: data, encoding: .utf8) : nil
}

func sleepDisabled() -> Bool {
    shell("ioreg -r -c IOPMrootDomain")?.contains(#"SleepDisabled" = Yes"#) ?? false
}

enum PM {
    static let sudoRule = "%admin ALL=(root) NOPASSWD: /usr/bin/pmset -a disablesleep 1, /usr/bin/pmset -a disablesleep 0\n"

    // true, если pmset уже можно запускать через sudo без пароля
    static var passwordless: Bool {
        guard let list = shell("sudo -n -l") else { return false }
        return list.contains("disablesleep")
    }

    // Одноразовая установка правила NOPASSWD (спрашивает пароль один раз)
    static func ensurePasswordless() -> Bool {
        if passwordless { return true }
        let tmp = "/tmp/opensleep.sudoers"
        guard let data = sudoRule.data(using: .utf8),
              (try? data.write(to: URL(fileURLWithPath: tmp))) != nil else { return false }
        let cmd = "visudo -cf \(tmp) >/dev/null && cp \(tmp) /etc/sudoers.d/opensleep && chmod 440 /etc/sudoers.d/opensleep && rm \(tmp)"
        return shell(cmd, admin: true) != nil && passwordless
    }

    static var isOn = false
    private static var caffeinateProc: Process?

    // Ассерт "не спать по бездействию" (caffeinate) — на macOS 26 disablesleep покрывает только крышку
    static func startKeepAlive() {
        guard caffeinateProc == nil else { return }
        let p = Process()
        p.executableURL = URL(fileURLWithPath: "/usr/bin/caffeinate")
        p.arguments = ["-si"]

        do { try p.run(); caffeinateProc = p } catch { caffeinateProc = nil }
    }

    static func stopKeepAlive() {
        caffeinateProc?.terminate()
        caffeinateProc = nil
    }

    static func set(_ disable: Int) -> Bool {
        shell("sudo -n /usr/bin/pmset -a disablesleep \(disable)") != nil
    }
    // ON: не спать + слежение за крышкой (яркость 0 при закрытии, возврат при открытии)
    static func enableMode() -> Bool {
        guard set(1) else { return false }
        isOn = true
        startKeepAlive()
        LidWatcher.shared.start()
        return true
    }

    // OFF: вернуть яркость и обычный сон
    static func disableMode() -> Bool {
        isOn = false
        stopKeepAlive()
        LidWatcher.shared.stop()
        return set(0)
    }
}

final class LidWatcher {
    static let shared = LidWatcher()
    private var timer: DispatchSourceTimer?
    private let q = DispatchQueue(label: "OpenSleep.watcher")
    private var saved: ([CGGammaValue], [CGGammaValue], [CGGammaValue], Int)?
    private var savedBrightness: Float?
    private var dimmed = false

    private init() {
        dlog("init: gamma watcher ready")
    }

    private func query() -> (closed: Bool, sleepOff: Bool) {
        let out = shell("ioreg -r -c IOPMrootDomain") ?? ""
        return (out.contains(#"AppleClamshellState" = Yes"#),
                out.contains(#"SleepDisabled" = Yes"#))
    }
    var lidClosed: Bool { query().closed }
    private var lastTick = Date()


    func dlog(_ s: String) {
        let line = "\(Date()) \(s)\n"
        if let fh = FileHandle(forWritingAtPath: "/tmp/opensleep.log") {
            fh.seekToEndOfFile(); fh.write(line.data(using: .utf8)!); fh.closeFile()
        } else {
            try? line.write(toFile: "/tmp/opensleep.log", atomically: false, encoding: .utf8)
        }
    }

    private func tick() {
        let id = CGMainDisplayID()
        let st = query()
        let now = Date()
        if now.timeIntervalSince(lastTick) > 30 {
            dlog("tick: пауза \(Int(now.timeIntervalSince(lastTick))) с — система будила-силась без нас")
        }
        lastTick = now
        if PM.isOn && !st.sleepOff {
            _ = PM.set(1)
            dlog("tick: disablesleep сброшен системой → восстановил")
        }
        if st.closed {
            guard saved == nil else { return }
            var r = [CGGammaValue](repeating: 0, count: 256)
            var g = r, b = r
            var cnt: UInt32 = 0
            CGGetDisplayTransferByTable(id, 256, &r, &g, &b, &cnt)
            var z = [CGGammaValue](repeating: 0.002, count: 256)
            CGSetDisplayTransferByTable(id, 256, &z, &z, &z)
            saved = (r, g, b, Int(cnt))
            if savedBrightness == nil {
                if let cur = Brightness.get(id), cur > 0.005 { savedBrightness = cur }
            }
            _ = Brightness.set(id, 0)
            dimmed = true
            dlog("tick: closed → gamma off + подсветка в 0")
        } else if let s = saved {
            var r = s.0, g = s.1, b = s.2
            CGSetDisplayTransferByTable(id, UInt32(max(s.3, 1)), &r, &g, &b)
            saved = nil
            if dimmed {
                _ = Brightness.set(id, savedBrightness ?? 0.75)
                savedBrightness = nil
                dimmed = false
            }
            dlog("tick: open → gamma restore + подсветка назад")
            // крышку открыли — человек за компьютером: ночной таймер сна отменяем
            if let model = (NSApp.delegate as? AppDelegate)?.model, model.timerEnd != nil {
                model.cancelTimer()
                dlog("tick: крышка открыта → таймер сна отменён")
            }
        }
    }

    func start() {
        dlog("start")
        guard timer == nil else { return }
        tick()
        let t = DispatchSource.makeTimerSource(queue: q)
        t.schedule(deadline: .now() + 2, repeating: 2)
        t.setEventHandler { [weak self] in self?.tick() }
        t.resume()
        timer = t
    }

    func stop() {
        dlog("stop")
        timer?.cancel()
        timer = nil
        q.sync {
            if dimmed {
                _ = Brightness.set(CGMainDisplayID(), savedBrightness ?? 0.75)
                savedBrightness = nil
                dimmed = false
                dlog("stop: подсветка restored")
            }
            if let s = saved {
                var r = s.0, g = s.1, b = s.2
                CGSetDisplayTransferByTable(CGMainDisplayID(), UInt32(max(s.3, 1)), &r, &g, &b)
                saved = nil
                dlog("stop: gamma restore")
            }
        }
    }
}

final class Model: ObservableObject {
    @Published var on: Bool
    @Published var busy = false

    @Published var error: String?

    init() {
        on = sleepDisabled()
        if let t = UserDefaults.standard.object(forKey: "timerEnd") as? Date, t > Date() {
            timerEnd = t; startTicker()   // таймер переживает перезапуск приложения
        } else {
            UserDefaults.standard.removeObject(forKey: "timerEnd")
        }
    }

    // Таймер: через N минут перевести Mac в обычный сон (даже с закрытой крышкой)
    @Published var timerEnd: Date?
    @Published var remaining: TimeInterval = 0
    private var ticker: Timer?

    func startTimer(minutes: Int) {
        timerEnd = Date().addingTimeInterval(TimeInterval(minutes * 60))
        UserDefaults.standard.set(timerEnd, forKey: "timerEnd")
        startTicker()
    }

    func cancelTimer() {
        timerEnd = nil
        UserDefaults.standard.removeObject(forKey: "timerEnd")
        ticker?.invalidate(); ticker = nil
    }

    private func startTicker() {
        ticker?.invalidate()
        ticker = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in self?.timerTick() }
    }

    private func timerTick() {
        guard let end = timerEnd else { return }
        remaining = end.timeIntervalSinceNow
        guard remaining <= 0 else { return }
        cancelTimer()
        guard on else { LidWatcher.shared.dlog("timer fired, но режим выключен — тихо отменён"); return }
        busy = true
        DispatchQueue.global().async {
            _ = PM.disableMode()               // вернуть обычный сон + убрать caffeinate + вернуть гамму
            _ = PM.set(0)                       // на всякий случай: сон должен вернуться гарантированно
            DispatchQueue.main.async {
                self.busy = false
                self.on = false
                let closed = LidWatcher.shared.lidClosed
                LidWatcher.shared.dlog("timer fired → режим выключен, крышка \(closed ? "закрыта → усыпляю" : "открыта → НЕ усыпаю")")
                if closed {  // спим только если крышка закрыта — как в сценарии таймера
                    _ = shell("/usr/bin/pmset sleepnow")
                    _ = shell("/usr/bin/osascript -e 'tell application \"System Events\" to sleep'")
                }
            }
        }
    }

    func toggle() {
        busy = true
        error = nil
        DispatchQueue.global().async {
            let target = !self.on
            let ok = PM.ensurePasswordless() && (target ? PM.enableMode() : PM.disableMode())
DispatchQueue.main.async {
                self.busy = false
                if !target { self.cancelTimer() }
                if ok {
                    self.on = target
                } else {
                    self.error = L("error")
                }
            }
        }
    }
}

struct ContentView: View {
    @ObservedObject var m: Model
    @AppStorage("showMenuBarIcon") var showIcon = true
    @State private var customMin = ""

    var body: some View {
        VStack(spacing: 14) {
            ZStack {
                Circle()
                    .fill(LinearGradient(colors: m.on ? [Color(red: 0.30, green: 0.27, blue: 0.78), Color(red: 0.20, green: 0.78, blue: 0.90)] : [Color.gray.opacity(0.55), Color.gray.opacity(0.3)],
                                         startPoint: .topLeading, endPoint: .bottomTrailing))
                    .frame(width: 64, height: 64)
                    .shadow(color: (m.on ? Color(red: 0.30, green: 0.27, blue: 0.78) : Color.gray).opacity(0.35), radius: 10, y: 3)
                Image(systemName: m.on ? "moon.fill" : "moon.zzz.fill")
                    .font(.system(size: 30))
                    .foregroundColor(.white)
            }
            .animation(.spring(response: 0.35, dampingFraction: 0.8), value: m.on)

            HStack(spacing: 6) {
                Circle().fill(m.on ? Color.green : Color.gray).frame(width: 8, height: 8)
                Text(m.on ? L("status.on") : L("status.off"))
                    .font(.caption).fontWeight(.semibold)
            }
            .padding(.horizontal, 12).padding(.vertical, 5)
            .background(Capsule().fill((m.on ? Color.green : Color.gray).opacity(0.14)))
            .foregroundColor(m.on ? Color.green : Color.secondary)

            Button {
                m.toggle()
            } label: {
                HStack(spacing: 8) {
                    if m.busy { ProgressView().controlSize(.small) }
                    Text(m.busy ? "…" : (m.on ? L("button.off") : L("button.on")))
                }
            }
            .buttonStyle(GlowButton(on: m.on))
            .disabled(m.busy)

            Group {
                if let e = m.error {
                    Label(e, systemImage: "exclamationmark.triangle.fill")
                        .foregroundColor(.red)
                } else {
                    Text(m.on ? L("hint.on") : L("hint.off"))
                }
            }
            .font(.footnote)
            .foregroundColor(.secondary)
            .multilineTextAlignment(.center)
            .padding(.horizontal, 6)

            Label(L("warn"), systemImage: "thermometer.medium")
                .font(.caption2).foregroundColor(.gray)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 8)

            HStack(spacing: 8) {
                Image(systemName: "timer")
                    .font(.footnote).foregroundColor(.secondary)
                if let end = m.timerEnd {
                    Text({ let s = max(0, Int(end.timeIntervalSinceNow)); return String(format: "%d:%02d", s / 60, s % 60) }())
                        .font(.system(.footnote, design: .monospaced)).fontWeight(.semibold)
                        .foregroundColor(Color(red: 0.30, green: 0.27, blue: 0.78))
                    Spacer()
                    Button {
                        m.cancelTimer()
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.footnote).foregroundColor(.secondary)
                    }
                    .buttonStyle(.plain)
                    .help(L("cancel"))
} else {
                    Spacer()
                    TextField(L("timer.custom"), text: $customMin)
                        .font(.caption).multilineTextAlignment(.center)
                        .frame(width: 44)
                        .padding(.vertical, 3)
                        .background(RoundedRectangle(cornerRadius: 6).fill(Color.gray.opacity(0.12)))
                    Button(action: applyCustomTimer) {
                        Image(systemName: "arrow.right.circle.fill")
                            .font(.footnote).foregroundColor(Color(red: 0.30, green: 0.27, blue: 0.78))
                    }
                    .buttonStyle(.plain)
                    .keyboardShortcut(.defaultAction)
                    Spacer()
                    ForEach([15, 30, 60], id: \.self) { mins in
                        Button {
                            if !m.on { m.toggle() }
                            m.startTimer(minutes: mins)
                        } label: {
                            Text(mins >= 60 ? "1 \(L("unit.hour"))" : "\(mins) \(L("unit.min"))")
                                .font(.caption).fontWeight(.medium)
                        }
                        .buttonStyle(.plain)
                        .padding(.horizontal, 8).padding(.vertical, 4)
                        .background(Capsule().fill(Color.accentColor.opacity(0.12)))
                    }
                }
            }

            Divider().padding(.horizontal, -8)
            Toggle(isOn: $showIcon) {
                Label(L("toggle.menubar"), systemImage: "menubar.dock.rectangle")
                    .font(.footnote)
            }
            .toggleStyle(.switch)
            .controlSize(.small)
            .toggleStyle(.switch)
            .controlSize(.small)
            // значок обновляется через KVO на UserDefaults (AppDelegate.observeValue) — работает на всех версиях macOS
        }
        .padding(20)
        .frame(width: 340, height: 495)
    }
    
    private func applyCustomTimer() {
        guard let v = Int(customMin), v > 0 else { return }
        if !m.on { m.toggle() }
        m.startTimer(minutes: v)
        customMin = ""
    }
}

struct GlowButton: ButtonStyle {
    var on: Bool
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 19, weight: .bold))
            .textCase(.uppercase)
            .foregroundColor(.white)
            .frame(width: 200, height: 50)
            .background(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(LinearGradient(colors: on ? [Color.red, Color.orange] : [Color.green, Color(red: 0.18, green: 0.68, blue: 0.64)],
                                         startPoint: .topLeading, endPoint: .bottomTrailing))
            )
            .shadow(color: (on ? Color.red : Color.green).opacity(configuration.isPressed ? 0.15 : 0.4),
                    radius: configuration.isPressed ? 4 : 10, y: 3)
            .scaleEffect(configuration.isPressed ? 0.96 : 1)
            .animation(.spring(response: 0.3, dampingFraction: 0.7), value: configuration.isPressed)
            .animation(.easeInOut(duration: 0.25), value: on)
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate, NSWindowDelegate {
    private var window: NSWindow?
    private var statusItem: NSStatusItem?
    let model = Model()

    func applicationDidFinishLaunching(_ note: Notification) {
        makeWindow()
        updateStatusIcon()
        if sleepDisabled() {  // режим уже включён — продолжаем слежение и keep-alive
            PM.isOn = true
            PM.startKeepAlive()
            LidWatcher.shared.start()
        }
        UserDefaults.standard.addObserver(self, forKeyPath: "showMenuBarIcon", options: [], context: nil)
    }

    override func observeValue(forKeyPath keyPath: String?, of object: Any?, change: [NSKeyValueChangeKey: Any]?, context: UnsafeMutableRawPointer?) {
        if keyPath == "showMenuBarIcon" { updateStatusIcon() }
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ app: NSApplication) -> Bool { false }
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        showWindow(); return true
    }


    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        hideAll()
        return .terminateCancel
    }

    private func hideAll() {
        window?.orderOut(nil)
        NSApp.setActivationPolicy(.accessory)
    }

    private func makeWindow() {
        let w = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 340, height: 495),
                         styleMask: [.titled, .closable, .miniaturizable],
                         backing: .buffered, defer: false)
        w.title = "OpenSleep"
        w.isReleasedWhenClosed = false
        w.delegate = self
        w.contentView = NSHostingView(rootView: ContentView(m: model))
        w.center()
        window = w
        showWindow()
    }

func showWindow() {
        alog("showWindow window=\(window != nil) visible=\(window?.isVisible ?? false)")
        guard let w = window else { makeWindow(); return }
        if w.isMiniaturized { w.deminiaturize(nil) }
        NSApp.setActivationPolicy(.regular)
        DispatchQueue.main.async {  // окну нужен следующий тик runloop после смены политики (macOS 26)
            NSApp.activate(ignoringOtherApps: true)
            w.orderFrontRegardless()
            w.makeKeyAndOrderFront(nil)
            self.alog("async show visible=\(w.isVisible) regular=\(NSApp.activationPolicy() == .regular)")
        }
    }

    private func alog(_ s: String) {
        if let fh = FileHandle(forWritingAtPath: "/tmp/opensleep.log") {
            fh.seekToEndOfFile(); fh.write("\(Date()) \(s)\n".data(using: .utf8)!); fh.closeFile()
        } else {
            try? "\(Date()) \(s)\n".write(toFile: "/tmp/opensleep.log", atomically: false, encoding: .utf8)
        }
    }

    func updateStatusIcon() {
        let show = UserDefaults.standard.object(forKey: "showMenuBarIcon") as? Bool ?? true
        alog("statusIcon show=\(show) exists=\(statusItem != nil)")
        if show {
            guard statusItem == nil else { return }
            let si = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
            if let b = si.button {
                let img = Bundle.main.image(forResource: "menubar_moon")
                    ?? NSImage(systemSymbolName: "moon", accessibilityDescription: "OpenSleep")
                img?.isTemplate = true
                img?.size = NSSize(width: 22, height: 22)
                b.image = img
                b.action = #selector(statusClicked)
                b.target = self
                b.toolTip = "OpenSleep"
            }
            statusItem = si
        } else if let si = statusItem {
            NSStatusBar.system.removeStatusItem(si)
            statusItem = nil
        }
    }

    @objc private func statusClicked() {
        alog("moon clicked")
        showWindow()
    }

    // Крестик: спрятать окно, приложение продолжает работать в фоне
    func windowShouldClose(_ sender: NSWindow) -> Bool {
        hideAll()
        return false
    }
}

@main
struct OpenSleepApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var delegate

    var body: some Scene {
        Settings { EmptyView() }
    }
}
