import Cocoa
import WebKit

final class WindowDragStrip: NSView {
    override func mouseDown(with event: NSEvent) {
        window?.performDrag(with: event)
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate, NSWindowDelegate, WKScriptMessageHandler {
    var window: NSWindow!
    var webView: WKWebView!

    func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
        if message.name == "dragWindow", let event = NSApp.currentEvent {
            window.performDrag(with: event)
        }
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        setupMainMenu()

        let screenFrame = NSScreen.main?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1280, height: 800)
        let w = min(1360, screenFrame.width * 0.88)
        let h = min(840, screenFrame.height * 0.86)
        let rect = NSRect(
            x: screenFrame.midX - w / 2,
            y: screenFrame.midY - h / 2,
            width: w,
            height: h
        )

        window = NSWindow(
            contentRect: rect,
            styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        window.title = "VolskiMetro"
        window.titleVisibility = .hidden
        window.titlebarAppearsTransparent = true
        window.isMovableByWindowBackground = true
        window.minSize = NSSize(width: 760, height: 500)
        window.collectionBehavior = [.fullScreenPrimary]
        window.delegate = self

        let config = WKWebViewConfiguration()
        config.preferences.setValue(true, forKey: "allowFileAccessFromFileURLs")
        config.userContentController.add(self, name: "dragWindow")

        webView = WKWebView(frame: window.contentView!.bounds, configuration: config)
        webView.autoresizingMask = [.width, .height]
        webView.setValue(false, forKey: "drawsBackground")

        // Native macOS trackpad rotation & pinch gestures forwarded smoothly to JS camera
        let rotGesture = NSRotationGestureRecognizer(target: self, action: #selector(handleRotation(_:)))
        webView.addGestureRecognizer(rotGesture)

        let magGesture = NSMagnificationGestureRecognizer(target: self, action: #selector(handleMagnify(_:)))
        webView.addGestureRecognizer(magGesture)

        window.contentView?.addSubview(webView)

        // Native top bezel drag strip so grabbing the top edge always drags the window
        let dragStrip = WindowDragStrip(frame: NSRect(x: 78, y: rect.height - 14, width: rect.width - 78, height: 14))
        dragStrip.autoresizingMask = [.width, .minYMargin]
        window.contentView?.addSubview(dragStrip)

        if let url = Bundle.main.url(forResource: "index", withExtension: "html") {
            webView.loadFileURL(url, allowingReadAccessTo: url.deletingLastPathComponent())
        }

        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    @objc func handleRotation(_ gesture: NSRotationGestureRecognizer) {
        let deg = -gesture.rotationInDegrees
        gesture.rotation = 0
        if abs(deg) > 0.05 {
            webView.evaluateJavaScript("if(window.cam){cam.rot = Math.round((cam.rot + \(deg)) * 10) / 10; applyTransform();}", completionHandler: nil)
        }
    }

    @objc func handleMagnify(_ gesture: NSMagnificationGestureRecognizer) {
        let delta = gesture.magnification
        gesture.magnification = 0
        let factor = 1.0 + delta
        if abs(delta) > 0.002 {
            let loc = gesture.location(in: webView)
            let jsX = loc.x
            let jsY = webView.bounds.height - loc.y
            webView.evaluateJavaScript("if(window.zoomAt){zoomAt(\(factor), \(jsX), \(jsY));}", completionHandler: nil)
        }
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        return true
    }

    private func setupMainMenu() {
        let mainMenu = NSMenu()

        let appItem = NSMenuItem()
        let appMenu = NSMenu()
        appMenu.addItem(withTitle: "О VolskiMetro", action: #selector(NSApplication.orderFrontStandardAboutPanel(_:)), keyEquivalent: "")
        appMenu.addItem(NSMenuItem.separator())
        appMenu.addItem(withTitle: "Завершить VolskiMetro", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        appItem.submenu = appMenu
        mainMenu.addItem(appItem)

        let viewItem = NSMenuItem()
        let viewMenu = NSMenu(title: "Вид")
        let fsItem = NSMenuItem(title: "На весь экран", action: #selector(NSWindow.toggleFullScreen(_:)), keyEquivalent: "f")
        fsItem.keyEquivalentModifierMask = [.command, .control]
        viewMenu.addItem(fsItem)
        viewMenu.addItem(NSMenuItem.separator())
        viewMenu.addItem(withTitle: "Повернуть на 90°", action: #selector(rotate90), keyEquivalent: "r")
        viewMenu.addItem(withTitle: "Вписать в экран", action: #selector(fitScreen), keyEquivalent: "0")
        viewItem.submenu = viewMenu
        mainMenu.addItem(viewItem)

        let winItem = NSMenuItem()
        let winMenu = NSMenu(title: "Окно")
        winMenu.addItem(withTitle: "Закрыть", action: #selector(NSWindow.performClose(_:)), keyEquivalent: "w")
        winMenu.addItem(withTitle: "Свернуть", action: #selector(NSWindow.performMiniaturize(_:)), keyEquivalent: "m")
        winItem.submenu = winMenu
        mainMenu.addItem(winItem)

        NSApp.mainMenu = mainMenu
    }

    @objc func rotate90() {
        webView.evaluateJavaScript("if(window.cam){cam.rot = (cam.rot % 180 === 0) ? 90 : 0; fitToScreen();}", completionHandler: nil)
    }

    @objc func fitScreen() {
        webView.evaluateJavaScript("if(window.cam){cam.rot = 0; fitToScreen();}", completionHandler: nil)
    }
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.regular)
app.run()
