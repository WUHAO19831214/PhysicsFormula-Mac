import AppKit
import ApplicationServices
import WebKit

final class Panel: NSPanel {
  override var canBecomeKey: Bool { true }
  override var canBecomeMain: Bool { true }
}
final class App: NSObject, NSApplicationDelegate, NSWindowDelegate, WKScriptMessageHandler,
  WKNavigationDelegate
{
  let hot = GlobalKey()
  let resources = Bundle.main.resourceURL!
  lazy var defaults = try! JSONDecoder().decode(
    Settings.self, from: Data(contentsOf: resources.appendingPathComponent("config/defaults.json")))
  lazy var groups = try! JSONSerialization.jsonObject(
    with: Data(contentsOf: resources.appendingPathComponent("config/symbols.json")))
  lazy var cfg = defaults
  var panel: Panel!
  var compact: CompactPanel?
  var collapseItem: NSMenuItem?
  var expandedFrameAtRestore: NSRect?
  var web: EquationView!
  var status: NSStatusItem!
  let menu = NSMenu()
  var target: NSRunningApplication?
  var toast: NSPanel?
  var loaded = false, prefs = false, composing = false, recording = false
  var pendingPrefs = false, pendingFonts = false, loadWarning = ""
  var keyboard: Any?
  var literalInput = false, inputBar = false
  var canPaste: Bool { target?.isTerminated == false && AXIsProcessTrusted() }
  func applicationDidFinishLaunching(_ n: Notification) {
    #if !SMOKE
      if FileManager.default.fileExists(atPath: Settings.url.path) {
        do {
          let saved = try JSONDecoder().decode(Settings.self, from: Data(contentsOf: Settings.url))
          try saved.validate(defaults)
          cfg = saved
        } catch { loadWarning = "无法读取快捷键配置，本次使用默认设置" }
      }
    #endif
    if cfg.fonts == nil { cfg.fonts = defaults.fonts }
    #if !SMOKE
      let conflicts = cfg.systemConflicts()
      if !conflicts.isEmpty {
        cfg.disabled += conflicts
        loadWarning = "与系统冲突的快捷键已停用，可在设置中改键"
      }
      NotificationCenter.default.addObserver(
        self, selector: #selector(toggle), name: .init("ToggleFormula"), object: nil)
      hot.install()
      do { try hot.update(cfg.global) } catch {
        cfg.hotkey = false
        loadWarning = "全局键已被占用，请从快捷键设置修改"
      }
      status = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
      status.button?.title = "ƒx"
      status.button?.toolTip = "物理公式"
      status.menu = menu
      menus()
    #endif
    panel = Panel(
      contentRect: NSRect(x: 0, y: 0, width: 678, height: 423),
      styleMask: [.titled, .closable, .resizable], backing: .buffered, defer: false)
    panel.title = "物理公式"
    panel.isFloatingPanel = true
    panel.hidesOnDeactivate = false
    panel.level = .floating
    panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
    panel.contentMinSize = NSSize(width: 605, height: 390)
    panel.isReleasedWhenClosed = false
    panel.delegate = self
    panel.center()
    let conf = WKWebViewConfiguration()
    conf.websiteDataStore = .nonPersistent()
    conf.userContentController.add(self, name: "host")
    web = EquationView(frame: panel.contentView!.bounds, configuration: conf)
    web.navigationDelegate = self
    web.allowDrop = { [weak self] in
      guard let self else { return false }
      return self.loaded && !self.prefs && !self.composing && !self.inputBar
    }
    web.dropHint = { [weak self] message in self?.js("notify", message, true) }
    web.highlight = { [weak self] active in self?.js("dragging", active) }
    web.receive = { [weak self] board in
      self?.readEquation(board, drop: true) ?? false
    }
    panel.contentView = web
    let dir = resources.appendingPathComponent("Web")
    web.loadFileURL(dir.appendingPathComponent("index.html"), allowingReadAccessTo: dir)
    keyboard = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] e in
      guard let self, e.window === self.panel, !self.composing else { return e }
      if self.recording, let name = Binding.event(e), name.contains("+") {
        self.js("capture", name)
        return nil
      }
      if self.prefs { return e }
      if self.loaded, !self.inputBar, Binding.event(e) == "Cmd+V" {
        return self.readEquation(.general, paste: true) ? nil : e
      }
      // Keep slot movement and typing in one ordered WebKit queue. Plain text and
      // Chinese subscripts stay with the normal macOS input method.
      if self.loaded, !self.literalInput,
        e.modifierFlags.intersection([.command, .control, .option]).isEmpty
      {
        if e.keyCode == 48 {
          self.js("step", e.modifierFlags.contains(.shift))
          return nil
        }
        if !e.modifierFlags.contains(.shift),
          let move = [
            123: "moveToPreviousChar", 124: "moveToNextChar", 125: "moveDown", 126: "moveUp",
            51: "deleteBackward", 117: "deleteForward",
          ][Int(e.keyCode)]
        {
          self.js("navigate", move)
          return nil
        }
        if let s = e.charactersIgnoringModifiers, s.count == 1, let c = s.first, c.isASCII,
          c.isLetter || c.isNumber || "=+-.<>,*/()".contains(c)
        {
          self.js("typeLetter", s)
          return nil
        }
      }
      if e.modifierFlags.contains(.command), e.keyCode == 43 {
        self.preferences()
        return nil
      }
      if e.modifierFlags.contains(.command), e.keyCode == 13 {
        self.hide()
        return nil
      }
      guard self.cfg.enabled, let name = Binding.event(e),
        let pair = self.cfg.keys.first(where: { $0.value == name }), pair.key != "show",
        !self.cfg.disabled.contains(pair.key)
      else { return e }
      if !e.isARepeat { self.js("action", pair.key) }
      return nil
    }
    #if SMOKE
      DispatchQueue.main.asyncAfter(deadline: .now() + 15) {
        print("WK timeout")
        exit(1)
      }
    #else
      show()
    #endif
  }
  func webView(
    _ webView: WKWebView, decidePolicyFor action: WKNavigationAction,
    decisionHandler: @escaping (WKNavigationActionPolicy) -> Void
  ) {
    decisionHandler(action.request.url?.isFileURL == true ? .allow : .cancel)
  }
  func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
    loaded = false
    webView.reload()
  }
  func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool
  {
    show()
    return true
  }
  func windowShouldClose(_ sender: NSWindow) -> Bool {
    hide()
    return false
  }
  @objc func expand() { show() }
  @objc func compactToggle() {
    if compact?.isVisible == true {
      show()
      return
    }
    guard !composing else {
      js("notify", "请先完成输入法选字", true)
      return
    }
    if compact == nil {
      let small = CompactPanel()
      small.handle.target = self
      small.handle.action = #selector(expand)
      small.handle.allowDrop = web.allowDrop
      small.handle.receive = web.receive
      compact = small
    }
    guard let compact else { return }
    if panel.frame != expandedFrameAtRestore || compact.screen == nil {
      CompactPanel.position(compact, at: panel.frame.topRight, in: panel.screen)
    }
    compact.orderFrontRegardless()
    panel.orderOut(nil)
    target = nil
    collapseItem?.title = "展开公式窗口"
    if NSApp.isActive { NSApp.deactivate() }
  }
  private func restorePanel() {
    guard let compact, compact.isVisible else { return }
    CompactPanel.position(panel, at: compact.frame.topRight, in: compact.screen)
    expandedFrameAtRestore = panel.frame
    compact.orderOut(nil)
    collapseItem?.title = "折叠为置顶小条"
  }
  func show(_ preferences: Bool = false) {
    restorePanel()
    if let top = NSWorkspace.shared.frontmostApplication,
      top.bundleIdentifier != Bundle.main.bundleIdentifier
    {
      target = top.bundleIdentifier == "com.microsoft.Word" ? top : nil
    }
    pendingPrefs = preferences
    NSApp.activate(ignoringOtherApps: true)
    panel.makeKeyAndOrderFront(nil)
    panel.makeFirstResponder(web)
    if loaded { js("present", preferences, canPaste) }
  }
  func hide() {
    restorePanel()
    panel.orderOut(nil)
    NSApp.hide(nil)
    target = nil
  }
  @objc func editFonts() {
    show()
    if loaded { js("openFonts") } else { pendingFonts = true }
  }
  @objc func toggle() {
    if recording, panel.isKeyWindow, let key = cfg.global {
      js("capture", key)
      return
    }
    if panel.isVisible && panel.isKeyWindow { hide() } else { show() }
  }
  @objc func preferences() { show(true) }
  @objc func toggleKeys() {
    var c = cfg
    c.enabled.toggle()
    save(c)
  }
  @objc func toggleGlobal() {
    var c = cfg
    c.hotkey = !c.hotkey || c.disabled.contains("show")
    c.disabled.removeAll { $0 == "show" }
    save(c)
  }
  @objc func togglePaste() {
    var c = cfg
    c.autoPaste.toggle()
    save(c)
  }
  @objc func toggleHide() {
    var c = cfg
    c.hideAfterCopy = c.hideAfterCopy != true
    save(c)
  }
  @objc func about() {
    NSApp.activate(ignoringOtherApps: true)
    NSApp.orderFrontStandardAboutPanel(options: [
      .credits: NSAttributedString(string: "PhysicsFormula for Mac · MathLive · KaTeX")
    ])
  }
  @objc func quit() { NSApp.terminate(nil) }
  func menus() {
    menu.removeAllItems()
    @discardableResult func item(_ s: String, _ sel: Selector, _ check: Bool? = nil) -> NSMenuItem {
      let it = menu.addItem(withTitle: s, action: sel, keyEquivalent: "")
      it.target = self
      if let check { it.state = check ? .on : .off }
      return it
    }
    let key =
      cfg.global?.replacingOccurrences(of: "Ctrl+", with: "⌃").replacingOccurrences(
        of: "Alt+", with: "⌥"
      ).replacingOccurrences(of: "Shift+", with: "⇧").replacingOccurrences(of: "Cmd+", with: "⌘")
      ?? ""
    item("显示 / 隐藏公式窗口    " + key, #selector(toggle))
    collapseItem = item(compact?.isVisible == true ? "展开公式窗口" : "折叠为置顶小条", #selector(compactToggle))
    menu.addItem(.separator())
    item("Aa  默认字体设置…", #selector(editFonts))
    item("快捷键与回填设置…", #selector(preferences))
    item("启用快捷键", #selector(toggleKeys), cfg.enabled)
    item("全局呼出", #selector(toggleGlobal), cfg.hotkey && !cfg.disabled.contains("show"))
    item("自动粘贴到 Word", #selector(togglePaste), cfg.autoPaste)
    item("复制后隐藏", #selector(toggleHide), cfg.hideAfterCopy == true)
    menu.addItem(.separator())
    let version =
      Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? ""
    item("关于物理公式  v" + version, #selector(about))
    item("退出物理公式", #selector(quit))
    if NSApp.mainMenu == nil {
      let root = NSMenu()
      func submenu(_ title: String) -> NSMenu {
        let parent = root.addItem(withTitle: title, action: nil, keyEquivalent: "")
        let result = NSMenu(title: title)
        parent.submenu = result
        return result
      }
      let app = submenu("物理公式")
      app.addItem(withTitle: "默认字体设置…", action: #selector(editFonts), keyEquivalent: "").target = self
      app.addItem(withTitle: "快捷键与回填设置…", action: #selector(preferences), keyEquivalent: ",")
        .target = self
      app.addItem(withTitle: "退出物理公式", action: #selector(quit), keyEquivalent: "q").target = self
      let edit = submenu("编辑")
      for (s, sel, k) in [
        ("撤销", "undo:", "z"), ("重做", "redo:", "Z"), ("剪切", "cut:", "x"), ("复制", "copy:", "c"),
        ("粘贴", "paste:", "v"), ("全选", "selectAll:", "a"),
      ] {
        edit.addItem(withTitle: s, action: NSSelectorFromString(sel), keyEquivalent: k)
      }
      NSApp.mainMenu = root
    }
  }
  func save(_ next: Settings) {
    var warning = ""
    do {
      try next.validate(defaults)
      if let id = next.systemConflicts().first {
        throw Issue("快捷键 " + (next.keys[id] ?? "") + " 已由 macOS 使用，请换一个组合键")
      }
      try hot.update(next.global)
      try next.write()
      cfg = next
      menus()
    } catch {
      try? hot.update(cfg.global)
      warning = (error as? Issue)?.description ?? "无法保存设置"
      if !panel.isVisible { notice(warning) }
    }
    js("configResult", cfg.object, warning)
  }
  func js(_ method: String, _ args: Any...) {
    guard loaded, let d = try? JSONSerialization.data(withJSONObject: args) else { return }
    let params = String(decoding: d, as: UTF8.self)
    web.evaluateJavaScript("window.editor." + method + "(..." + params + ")") { _, error in
      if let error { NSLog("Editor %@", error.localizedDescription) }
    }
  }
  func userContentController(
    _ controller: WKUserContentController, didReceive message: WKScriptMessage
  ) {
    guard message.frameInfo.isMainFrame, let body = message.body as? [String: Any],
      let event = body["event"] as? String
    else { return }
    do {
      switch event {
      case "ready":
        // Install our drop types after WebKit has initialized its content view.
        web.registerForDraggedTypes(ImportedEquation.supported)
        loaded = true
        js(
          "configure",
          [
            "families": FontLibrary.lists, "config": cfg.object, "defaults": defaults.object,
            "groups": groups,
            "canPaste": canPaste,
          ] as [String: Any])
        if pendingPrefs { js("openPrefs") }
        if pendingFonts {
          js("openFonts")
          pendingFonts = false
        }
        if !loadWarning.isEmpty { js("notify", loadWarning, true) }
        #if SMOKE
          #if SCREENSHOTS
            guideScreenshots(web)
          #else
            smoke(web)
          #endif
        #endif
      case "save":
        if let obj = body["config"] as? [String: Any] {
          let c = try JSONDecoder().decode(
            Settings.self, from: JSONSerialization.data(withJSONObject: obj))
          save(c)
        }
      case "hide": hide()
      case "collapse": compactToggle()
      case "preferences": prefs = body["open"] as? Bool ?? false
      case "literal":
        literalInput = body["active"] as? Bool ?? false
        inputBar = body["bar"] as? Bool ?? false
      case "recording": recording = body["active"] as? Bool ?? false
      case "composing": composing = body["active"] as? Bool ?? false
      case "access":
        NSWorkspace.shared.open(
          URL(
            string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")!
        )
      case "fontData":
        // Only local Book Antiqua variants can be requested. They stay in the in-memory view.
        let italic = body["italic"] as? Bool ?? true
        let bold = body["bold"] as? Bool ?? false
        if let url = FontLibrary.url(LetterStyle("Book Antiqua", italic), bold: bold),
          let d = try? Data(contentsOf: url)
        {
          js("bookFont", italic, d.base64EncodedString(), bold)
        }
      case "fontPreview":
        guard let obj = body["fonts"] as? [String: Any] else { return }
        let profile = try JSONDecoder().decode(
          FontProfile.self, from: JSONSerialization.data(withJSONObject: obj))
        try profile.validate()
        let sample =
          "<math><msub><mi>F</mi><mtext>合</mtext></msub><mo>=</mo><mi>m</mi><mi>a</mi><mspace/><mspace/><mspace/><mspace/><msub><mi>v</mi><mn>0</mn></msub><mo>=</mo><mn>9.8</mn><mspace/><mtext>m/s</mtext></math>"
        let example = (body["xml"] as? String).flatMap { try? Formula.read($0) }
        let formula = try example ?? Formula.read(sample)
        do {
          js("renderFontPreview", try Typesetter(profile).layout(formula).sample, example != nil)
        } catch { js("renderFontPreview", NSNull(), false) }
      case "read": _ = readEquation(.general)
      case "export":
        guard let xml = body["xml"] as? String else { throw Issue("无公式内容") }
        let formula = try Formula.read(xml)
        let result = try exportRTF(
          formula, size: cfg.size, classic: cfg.format == "mt", fonts: cfg.profile)
        let pb = NSPasteboard.general
        pb.clearContents()
        guard pb.setData(result, forType: .rtf) else { throw Issue("剪贴板写入失败，请重试") }
        let hidden = cfg.hideAfterCopy == true
        let dest = canPaste && cfg.autoPaste ? target : nil
        let version = pb.changeCount
        js("result", true, "", hidden)
        if hidden { hide() }
        deliver(dest, version, hidden: hidden)
      default: break
      }
    } catch {
      js("result", false, (error as? Issue)?.description ?? "无法解析公式，请检查输入")
    }
  }
  // A failed ⌘V with a recognized object must not fall through to the
  // picture/text representation. A rejected drag should report failure.
  private func readEquation(_ board: NSPasteboard, paste: Bool = false, drop: Bool = false) -> Bool
  {
    do {
      guard let equation = try ImportedEquation.read(board, paste: paste) else { return false }
      if drop {
        // A drop is not permission to paste over a previous Word selection.
        restorePanel()
        target = nil
        js("pasteTarget", false)
        NSApp.activate(ignoringOtherApps: true)
        panel.makeKeyAndOrderFront(nil)
        panel.makeFirstResponder(web)
      }
      js("loadEquation", equation.value, equation.source)
      return true
    } catch {
      let msg = (error as? Issue)?.description ?? "无法解析，原公式已保留"
      if compact?.isVisible == true { notice(msg) } else { js("notify", msg, true) }
      return paste
    }
  }
  func deliver(_ dest: NSRunningApplication?, _ version: Int, hidden: Bool) {
    let manual = "公式已复制，在 Word 按 ⌘V 粘贴"
    if !hidden, dest == nil {
      js("notify", manual)
      return
    }
    guard let dest, !dest.isTerminated, dest.bundleIdentifier == "com.microsoft.Word" else {
      notice(manual)
      return
    }
    guard dest.activate(options: []) else {
      notice(manual)
      return
    }
    DispatchQueue.main.asyncAfter(deadline: .now() + 0.20) { [weak self] in
      guard let self else { return }
      guard NSPasteboard.general.changeCount == version else {
        self.notice("剪贴板已变化，未自动粘贴")
        return
      }
      guard self.panel.isVisible != hidden, !self.panel.isKeyWindow,
        !dest.isTerminated, AXIsProcessTrusted(),
        NSWorkspace.shared.frontmostApplication?.processIdentifier == dest.processIdentifier,
        let down = CGEvent(keyboardEventSource: nil, virtualKey: 9, keyDown: true),
        let up = CGEvent(keyboardEventSource: nil, virtualKey: 9, keyDown: false)
      else {
        self.notice(manual)
        return
      }
      down.flags = .maskCommand
      up.flags = .maskCommand
      down.postToPid(dest.processIdentifier)
      up.postToPid(dest.processIdentifier)
      if hidden {
        self.notice("已向 Word 发送粘贴")
      } else {
        self.target = nil
        self.js("pasteTarget", false)
        self.js("notify", "已向 Word 发送粘贴")
      }
    }
  }
  func notice(_ text: String) {
    toast?.orderOut(nil)
    let field = NSTextField(labelWithString: text)
    field.font = .systemFont(ofSize: 14, weight: .medium)
    field.textColor = .white
    field.sizeToFit()
    let screen = panel.screen?.visibleFrame ?? NSScreen.main!.visibleFrame
    let size = field.frame.width + 40
    let n = NSPanel(
      contentRect: NSRect(x: screen.midX - size / 2, y: screen.maxY - 86, width: size, height: 40),
      styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
    n.level = .popUpMenu
    n.ignoresMouseEvents = true
    n.hidesOnDeactivate = false
    n.canHide = false
    n.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
    n.isOpaque = false
    n.backgroundColor = .clear
    n.hasShadow = true
    let v = n.contentView!
    v.wantsLayer = true
    v.layer?.cornerRadius = 12
    v.layer?.backgroundColor = NSColor(calibratedWhite: 0.13, alpha: 0.94).cgColor
    field.setFrameOrigin(NSPoint(x: 20, y: (40 - field.frame.height) / 2))
    v.addSubview(field)
    n.orderFrontRegardless()
    toast = n
    DispatchQueue.main.asyncAfter(deadline: .now() + 2) { [weak n] in n?.orderOut(nil) }
  }
}
let app = NSApplication.shared
let delegate = App()
app.setActivationPolicy(.accessory)
app.delegate = delegate
app.run()
