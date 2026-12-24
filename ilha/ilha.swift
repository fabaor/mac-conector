// mac-ilha: "Ilha Dinamica" do mac-conector. Mostra no topo da tela quando um robo esta agindo,
// com botao Parar, atalho global ⌘⇧. (panico) e log local diario.
// Compilar: swiftc -O -swift-version 5 ilha.swift -o mac-ilha
// Uso: mac-ilha daemon | show --bot "Nome" --action "Texto" [--ttl 5] | hide | panic [motivo] | resume | status [--json]
import AppKit
import Carbon

let fm = FileManager.default
let home = NSHomeDirectory()
let baseDir = home + "/.mac-conector"
let sockPath = baseDir + "/ilha.sock"
let panicPath = baseDir + "/panic"
let logDir = baseDir + "/logs"
let defaultBot = "Robô"

// ---------- util ----------
func ensureDirs() {
    try? fm.createDirectory(atPath: logDir, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
}
func isoNow() -> String {
    let f = ISO8601DateFormatter(); f.formatOptions = [.withInternetDateTime]; f.timeZone = .current
    return f.string(from: Date())
}
func dayNow() -> String {
    let f = DateFormatter(); f.dateFormat = "yyyy-MM-dd"; f.locale = Locale(identifier: "en_US_POSIX")
    return f.string(from: Date())
}
func clean(_ s: String?, _ maxLen: Int = 80) -> String {
    guard var t = s else { return "" }
    t = t.replacingOccurrences(of: "\n", with: " ").replacingOccurrences(of: "\r", with: " ").trimmingCharacters(in: .whitespaces)
    return t.count > maxLen ? String(t.prefix(maxLen)) + "…" : t
}
func appendLog(bot: String, action: String, status: String) {
    ensureDirs()
    let o: [String: Any] = ["timestamp": isoNow(), "bot": clean(bot, 40), "action": clean(action, 120), "status": status]
    guard var d = try? JSONSerialization.data(withJSONObject: o, options: [.sortedKeys, .withoutEscapingSlashes]) else { return }
    d.append(0x0A)
    let p = logDir + "/" + dayNow() + ".jsonl"
    if !fm.fileExists(atPath: p) { fm.createFile(atPath: p, contents: nil, attributes: [.posixPermissions: 0o600]) }
    if let fh = FileHandle(forWritingAtPath: p) { fh.seekToEndOfFile(); fh.write(d); fh.closeFile() }
}
func isPanicked() -> Bool { fm.fileExists(atPath: panicPath) }
func setPanic(_ why: String) {
    ensureDirs()
    let o: [String: Any] = ["since": isoNow(), "by": clean(why, 60)]
    if let d = try? JSONSerialization.data(withJSONObject: o, options: [.sortedKeys]) { fm.createFile(atPath: panicPath, contents: d, attributes: [.posixPermissions: 0o600]) }
}
func clearPanic() { try? fm.removeItem(atPath: panicPath) }
func jsonStr(_ o: [String: Any]) -> String {
    guard let d = try? JSONSerialization.data(withJSONObject: o, options: [.sortedKeys, .withoutEscapingSlashes]) else { return "{}" }
    return String(data: d, encoding: .utf8) ?? "{}"
}

// ---------- cliente (CLI) ----------
func sendToDaemon(_ req: [String: Any], timeoutMs: Int = 400) -> [String: Any]? {
    let fd = socket(AF_UNIX, SOCK_STREAM, 0)
    if fd < 0 { return nil }
    defer { close(fd) }
    var tv = timeval(tv_sec: timeoutMs / 1000, tv_usec: Int32((timeoutMs % 1000) * 1000))
    setsockopt(fd, SOL_SOCKET, SO_RCVTIMEO, &tv, socklen_t(MemoryLayout<timeval>.size))
    setsockopt(fd, SOL_SOCKET, SO_SNDTIMEO, &tv, socklen_t(MemoryLayout<timeval>.size))
    var addr = sockaddr_un(); addr.sun_family = sa_family_t(AF_UNIX)
    let bytes = Array(sockPath.utf8)
    if bytes.count >= MemoryLayout.size(ofValue: addr.sun_path) { return nil }
    withUnsafeMutableBytes(of: &addr.sun_path) { buf in for (i, b) in bytes.enumerated() { buf[i] = b }; buf[bytes.count] = 0 }
    let ok = withUnsafePointer(to: &addr) { p in p.withMemoryRebound(to: sockaddr.self, capacity: 1) { connect(fd, $0, socklen_t(MemoryLayout<sockaddr_un>.size)) } }
    if ok != 0 { return nil }
    var out = (jsonStr(req) + "\n").data(using: .utf8)!
    out.withUnsafeBytes { _ = write(fd, $0.baseAddress, out.count) }
    var buf = [UInt8](repeating: 0, count: 8192); var resp = Data()
    while true {
        let n = read(fd, &buf, buf.count)
        if n <= 0 { break }
        resp.append(contentsOf: buf[0..<n])
        if buf[0..<n].contains(0x0A) { break }
    }
    return (try? JSONSerialization.jsonObject(with: resp)) as? [String: Any]
}

func cliMain(_ args: [String]) -> Int32 {
    let cmd = args[0]
    var opts: [String: String] = [:]
    var i = 1
    while i < args.count {
        let a = args[i]
        if a.hasPrefix("--") {
            let k = String(a.dropFirst(2))
            if i + 1 < args.count && !args[i + 1].hasPrefix("--") { opts[k] = args[i + 1]; i += 2 } else { opts[k] = "true"; i += 1 }
        } else { if opts["why"] == nil { opts["why"] = a }; i += 1 }
    }
    var req: [String: Any] = ["cmd": cmd]
    if let b = opts["bot"] { req["bot"] = b }
    if let a = opts["action"] { req["action"] = a }
    if let t = opts["ttl"], let v = Double(t) { req["ttl"] = v }
    if let s = opts["status"] { req["status"] = s }
    if let w = opts["why"] { req["why"] = w }
    let known = ["show", "hide", "panic", "resume", "status", "log"]
    if !known.contains(cmd) {
        print("Uso: mac-ilha daemon | show --bot \"Nome\" --action \"Texto\" [--ttl 5] | hide | panic [motivo] | resume | status [--json] | log --bot X --action Y [--status ok]")
        return 2
    }
    if var r = sendToDaemon(req) {
        let running = true; r["daemon"] = running
        if opts["json"] != nil || cmd == "status" { print(jsonStr(r)) }
        else { print(r["message"] as? String ?? jsonStr(r)) }
        return (r["ok"] as? Bool) == false ? 1 : 0
    }
    // daemon fora do ar: panico/retomar/log/status continuam funcionando por arquivo
    var r: [String: Any] = ["ok": true, "daemon": false]
    switch cmd {
    case "panic":
        setPanic(opts["why"] ?? "cli"); appendLog(bot: opts["bot"] ?? defaultBot, action: "pânico ativado (" + (opts["why"] ?? "cli") + ")", status: "panic")
        r["message"] = "Pânico ativado (Ilha fora do ar; a flag vale mesmo assim)."
    case "resume":
        clearPanic(); appendLog(bot: opts["bot"] ?? defaultBot, action: "retomado", status: "resumed")
        r["message"] = "Retomado."
    case "log":
        appendLog(bot: opts["bot"] ?? defaultBot, action: opts["action"] ?? "", status: opts["status"] ?? "ok")
        r["message"] = "Registrado."
    case "show", "hide":
        r["message"] = "Ilha fora do ar (nada a mostrar)."; r["ok"] = cmd == "hide"
    default: break
    }
    r["panic"] = isPanicked()
    if cmd == "status" || opts["json"] != nil { print(jsonStr(r)) } else { print(r["message"] as? String ?? jsonStr(r)) }
    return 0
}

// ---------- interface ----------
// botao so visual: deixa o clique passar para a PillView
final class PillButton: NSButton {
    override func hitTest(_ point: NSPoint) -> NSView? { nil }
}
final class PillView: NSView {
    let dot = CALayer()
    let label = NSTextField(labelWithString: "")
    let button = PillButton(title: "Parar", target: nil, action: nil)
    var onButton: (() -> Void)?
    let H: CGFloat = 36

    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
        let fx = NSVisualEffectView(frame: bounds)
        fx.material = .hudWindow; fx.blendingMode = .behindWindow; fx.state = .active
        fx.appearance = NSAppearance(named: .vibrantDark)
        fx.wantsLayer = true; fx.layer?.cornerRadius = H / 2; fx.layer?.masksToBounds = true
        fx.autoresizingMask = [.width, .height]
        addSubview(fx)
        layer?.cornerRadius = H / 2
        layer?.borderWidth = 0.5
        layer?.borderColor = NSColor.white.withAlphaComponent(0.18).cgColor
        layer?.shadowColor = NSColor.black.cgColor; layer?.shadowOpacity = 0.35; layer?.shadowRadius = 10; layer?.shadowOffset = CGSize(width: 0, height: -3)

        dot.frame = CGRect(x: 0, y: 0, width: 9, height: 9); dot.cornerRadius = 4.5
        layer?.addSublayer(dot)

        label.font = .systemFont(ofSize: 13, weight: .medium)
        label.textColor = .white
        label.lineBreakMode = .byTruncatingTail
        addSubview(label)

        button.isBordered = false
        button.wantsLayer = true
        button.layer?.backgroundColor = NSColor.systemRed.withAlphaComponent(0.85).cgColor
        button.layer?.cornerRadius = 11
        button.attributedTitle = NSAttributedString(string: "Parar", attributes: [.foregroundColor: NSColor.white, .font: NSFont.systemFont(ofSize: 12, weight: .semibold)])
        button.target = self; button.action = #selector(tapped)
        addSubview(button)
    }
    required init?(coder: NSCoder) { fatalError() }
    @objc func tapped() { onButton?() }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    // clique direto na area do botao (a janela nunca vira ativa, entao nao depende do NSButton)
    override func mouseDown(with event: NSEvent) {
        let p = convert(event.locationInWindow, from: nil)
        if button.frame.insetBy(dx: -4, dy: -6).contains(p) { onButton?() }
    }

    func setPulse(_ on: Bool) {
        dot.removeAnimation(forKey: "pulse")
        guard on else { return }
        let a = CABasicAnimation(keyPath: "opacity")
        a.fromValue = 1.0; a.toValue = 0.25; a.duration = 0.7; a.autoreverses = true; a.repeatCount = .infinity
        dot.add(a, forKey: "pulse")
    }

    // monta o conteudo e devolve a largura ideal
    func configure(bot: String, action: String, paused: Bool) -> CGFloat {
        let text = NSMutableAttributedString()
        if paused {
            text.append(NSAttributedString(string: "Pausado", attributes: [.foregroundColor: NSColor.systemRed, .font: NSFont.systemFont(ofSize: 13, weight: .semibold)]))
            text.append(NSAttributedString(string: "  ·  robôs bloqueados  ·  ⌘⇧. retoma", attributes: [.foregroundColor: NSColor.white.withAlphaComponent(0.85), .font: NSFont.systemFont(ofSize: 13)]))
            button.attributedTitle = NSAttributedString(string: "Retomar", attributes: [.foregroundColor: NSColor.white, .font: NSFont.systemFont(ofSize: 12, weight: .semibold)])
            button.layer?.backgroundColor = NSColor.systemGreen.withAlphaComponent(0.8).cgColor
            dot.backgroundColor = NSColor.systemRed.cgColor
        } else {
            text.append(NSAttributedString(string: bot, attributes: [.foregroundColor: NSColor.white, .font: NSFont.systemFont(ofSize: 13, weight: .semibold)]))
            if !action.isEmpty {
                text.append(NSAttributedString(string: "  ·  " + action, attributes: [.foregroundColor: NSColor.white.withAlphaComponent(0.8), .font: NSFont.systemFont(ofSize: 13)]))
            }
            button.attributedTitle = NSAttributedString(string: "Parar", attributes: [.foregroundColor: NSColor.white, .font: NSFont.systemFont(ofSize: 12, weight: .semibold)])
            button.layer?.backgroundColor = NSColor.systemRed.withAlphaComponent(0.85).cgColor
            dot.backgroundColor = NSColor.systemGreen.cgColor
        }
        label.attributedStringValue = text
        setPulse(!paused)
        let tw = min(ceil(text.size().width) + 10, 440)
        let bw: CGFloat = paused ? 64 : 52
        let w = 14 + 9 + 9 + tw + 12 + bw + 8
        let y = (H - 22) / 2
        dot.frame = CGRect(x: 14, y: (H - 9) / 2, width: 9, height: 9)
        label.frame = CGRect(x: 14 + 9 + 9, y: (H - 18) / 2, width: tw, height: 18)
        button.frame = CGRect(x: w - bw - 8, y: y, width: bw, height: 22)
        return w
    }
}

final class Island: NSObject, NSApplicationDelegate {
    var panel: NSPanel!
    var pill: PillView!
    var serverFd: Int32 = -1
    var hideTimer: Timer?
    var visible = false
    var lastBot = defaultBot
    var lastAction = ""
    var hotkeyOK = false
    var hotkeyRef: EventHotKeyRef?

    func applicationDidFinishLaunching(_ n: Notification) {
        NSApp.setActivationPolicy(.accessory)
        panel = NSPanel(contentRect: NSRect(x: 0, y: 0, width: 260, height: 36),
                        styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.level = .statusBar
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        panel.hidesOnDeactivate = false
        panel.isFloatingPanel = true
        panel.becomesKeyOnlyIfNeeded = true
        panel.isMovable = false
        panel.ignoresMouseEvents = false
        panel.animationBehavior = .none
        pill = PillView(frame: NSRect(x: 0, y: 0, width: 260, height: 36))
        pill.onButton = { [weak self] in self?.buttonPressed() }
        panel.contentView = pill
        registerHotkey()
        startServer()
        if isPanicked() { showPaused() }
        appendLog(bot: "Ilha", action: "ilha iniciada" + (hotkeyOK ? " (atalho ⌘⇧. ativo)" : " (atalho ⌘⇧. indisponível)"), status: "info")
    }

    func place(width: CGFloat) {
        guard let scr = NSScreen.screens.first else { return }
        let f = scr.frame
        var top = scr.visibleFrame.maxY
        if #available(macOS 12.0, *), scr.safeAreaInsets.top > 0 { top = f.maxY - scr.safeAreaInsets.top }
        let h: CGFloat = 36
        let y = top - h - 6
        panel.setFrame(NSRect(x: f.midX - width / 2, y: y, width: width, height: h), display: true)
        pill.frame = NSRect(x: 0, y: 0, width: width, height: h)
    }

    func present(width: CGFloat) {
        place(width: width)
        if !visible {
            visible = true
            panel.alphaValue = 0
            panel.orderFrontRegardless()
            NSAnimationContext.runAnimationGroup { c in c.duration = 0.18; panel.animator().alphaValue = 1 }
        } else {
            panel.orderFrontRegardless()
        }
    }

    func hideNow() {
        hideTimer?.invalidate(); hideTimer = nil
        guard visible else { return }
        visible = false
        pill.setPulse(false)
        NSAnimationContext.runAnimationGroup({ c in c.duration = 0.2; panel.animator().alphaValue = 0 }, completionHandler: { [weak self] in
            guard let s = self, !s.visible else { return }
            s.panel.orderOut(nil)
        })
    }

    func showActive(bot: String, action: String, ttl: Double) {
        lastBot = bot; lastAction = action
        if isPanicked() { showPaused(); return }
        let w = pill.configure(bot: bot, action: action, paused: false)
        present(width: w)
        hideTimer?.invalidate()
        hideTimer = Timer.scheduledTimer(withTimeInterval: max(0.5, ttl), repeats: false) { [weak self] _ in
            guard let s = self else { return }
            if isPanicked() { s.showPaused() } else { s.hideNow() }
        }
    }

    func showPaused() {
        hideTimer?.invalidate(); hideTimer = nil
        let w = pill.configure(bot: "", action: "", paused: true)
        present(width: w)
    }

    func buttonPressed() {
        if isPanicked() { doResume(by: "botão Retomar") } else { doPanic(by: "botão Parar") }
    }

    func doPanic(by: String) {
        setPanic(by)
        appendLog(bot: lastBot, action: "pânico ativado (" + by + ")", status: "panic")
        showPaused()
    }
    func doResume(by: String) {
        clearPanic()
        appendLog(bot: lastBot, action: "retomado (" + by + ")", status: "resumed")
        hideNow()
    }

    func registerHotkey() {
        var spec = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        let me = Unmanaged.passUnretained(self).toOpaque()
        let h: EventHandlerUPP = { _, _, userData in
            guard let ud = userData else { return noErr }
            let s = Unmanaged<Island>.fromOpaque(ud).takeUnretainedValue()
            DispatchQueue.main.async { if isPanicked() { s.doResume(by: "atalho ⌘⇧.") } else { s.doPanic(by: "atalho ⌘⇧.") } }
            return noErr
        }
        InstallEventHandler(GetApplicationEventTarget(), h, 1, &spec, me, nil)
        let id = EventHotKeyID(signature: OSType(0x4D494C48), id: 1) // 'MILH'
        let st = RegisterEventHotKey(UInt32(kVK_ANSI_Period), UInt32(cmdKey | shiftKey), id, GetApplicationEventTarget(), 0, &hotkeyRef)
        hotkeyOK = st == noErr
    }

    // ---------- servidor unix socket ----------
    func startServer() {
        ensureDirs()
        unlink(sockPath)
        serverFd = socket(AF_UNIX, SOCK_STREAM, 0)
        var addr = sockaddr_un(); addr.sun_family = sa_family_t(AF_UNIX)
        let bytes = Array(sockPath.utf8)
        withUnsafeMutableBytes(of: &addr.sun_path) { buf in for (i, b) in bytes.enumerated() { buf[i] = b }; buf[bytes.count] = 0 }
        let b = withUnsafePointer(to: &addr) { p in p.withMemoryRebound(to: sockaddr.self, capacity: 1) { Darwin.bind(serverFd, $0, socklen_t(MemoryLayout<sockaddr_un>.size)) } }
        if b != 0 || listen(serverFd, 16) != 0 { appendLog(bot: "Ilha", action: "falha ao abrir socket", status: "error"); return }
        chmod(sockPath, 0o600)
        let fd = serverFd
        DispatchQueue.global(qos: .utility).async { [weak self] in
            while true {
                let c = accept(fd, nil, nil)
                if c < 0 { if errno == EINTR { continue }; break }
                var tv = timeval(tv_sec: 1, tv_usec: 0)
                setsockopt(c, SOL_SOCKET, SO_RCVTIMEO, &tv, socklen_t(MemoryLayout<timeval>.size))
                var data = Data(); var buf = [UInt8](repeating: 0, count: 4096)
                while data.count < 65536 {
                    let n = read(c, &buf, buf.count)
                    if n <= 0 { break }
                    data.append(contentsOf: buf[0..<n])
                    if buf[0..<n].contains(0x0A) { break }
                }
                let req = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] ?? [:]
                var resp: [String: Any] = [:]
                DispatchQueue.main.sync { resp = self?.handle(req) ?? ["ok": false] }
                let out = (jsonStr(resp) + "\n").data(using: .utf8)!
                out.withUnsafeBytes { _ = write(c, $0.baseAddress, out.count) }
                close(c)
            }
        }
    }

    func handle(_ req: [String: Any]) -> [String: Any] {
        let cmd = req["cmd"] as? String ?? ""
        let bot = clean(req["bot"] as? String ?? defaultBot, 40)
        switch cmd {
        case "show":
            let action = clean(req["action"] as? String, 80)
            let ttl = (req["ttl"] as? NSNumber)?.doubleValue ?? 5
            let status = req["status"] as? String ?? "running"
            appendLog(bot: bot, action: action, status: isPanicked() ? "blocked" : status)
            showActive(bot: bot, action: action, ttl: ttl)
            return ["ok": true, "panic": isPanicked(), "message": "mostrando"]
        case "hide":
            if isPanicked() { showPaused() } else { hideNow() }
            return ["ok": true, "panic": isPanicked(), "message": "ocultando"]
        case "panic":
            let why = clean(req["why"] as? String ?? "comando", 40)
            if !isPanicked() { doPanic(by: why) } else { showPaused() }
            return ["ok": true, "panic": true, "message": "Pânico ativado. Robôs bloqueados até resume."]
        case "resume":
            let why = clean(req["why"] as? String ?? "comando", 40)
            if isPanicked() { doResume(by: why) } else { hideNow() }
            return ["ok": true, "panic": false, "message": "Retomado."]
        case "log":
            appendLog(bot: bot, action: clean(req["action"] as? String, 120), status: req["status"] as? String ?? "ok")
            return ["ok": true, "panic": isPanicked()]
        case "status":
            return ["ok": true, "daemon": true, "visible": visible, "panic": isPanicked(), "hotkey": hotkeyOK ? "⌘⇧." : "indisponível",
                    "lastBot": lastBot, "lastAction": lastAction, "log": logDir + "/" + dayNow() + ".jsonl", "pid": ProcessInfo.processInfo.processIdentifier]
        default:
            return ["ok": false, "error": "comando desconhecido: " + cmd]
        }
    }
}

let args = Array(CommandLine.arguments.dropFirst())
if args.first == "daemon" {
    ensureDirs()
    // uma instancia so: se o socket ja responde, sai
    if sendToDaemon(["cmd": "status"], timeoutMs: 300) != nil { exit(0) }
    let app = NSApplication.shared
    let delegate = Island()
    app.delegate = delegate
    app.run()
} else if let _ = args.first {
    exit(cliMain(args))
} else {
    _ = cliMain(["help"])
    exit(2)
}
