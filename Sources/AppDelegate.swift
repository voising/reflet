import AVFoundation
import AppKit

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private let model = MirrorModel()
    private let store = FrameStore()
    private let cameraMenu = NSMenu(title: "Camera")
    private var camera: Camera!
    private var window: NSWindow!
    private var activity: NSObjectProtocol?
    private var keyMonitor: Any?

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.mainMenu = makeMenu()
        let model = model, store = store
        model.onDelayChange = { store.setDelay(Double($0)) }
        model.onSleep = { [weak self] in self?.hideCursor() }
        camera = Camera(store: store) { model.status = $0 }

        window = makeWindow()
        window.contentView = MirrorView(store: store, model: model)
        window.center()
        window.makeKeyAndOrderFront(nil)
        window.toggleFullScreen(nil)

        keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            self?.handleKey(event) == true ? nil : event
        }
        // You're standing back from the Mac, so nothing else keeps the screen on.
        activity = ProcessInfo.processInfo.beginActivity(
            options: [.userInitiated, .idleDisplaySleepDisabled], reason: "Showing the mirror")
        camera.start()
        model.wake()
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }

    private func makeWindow() -> NSWindow {
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 1280, height: 720),
                              styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
                              backing: .buffered, defer: false)
        window.title = "Reflet"
        window.titleVisibility = .hidden
        window.titlebarAppearsTransparent = true
        window.backgroundColor = .black
        window.collectionBehavior = .fullScreenPrimary
        window.isReleasedWhenClosed = false
        window.minSize = NSSize(width: 480, height: 270)
        return window
    }

    private func hideCursor() {
        if NSApp.isActive, window.isKeyWindow, window.styleMask.contains(.fullScreen) {
            NSCursor.setHiddenUntilMouseMoves(true)
        }
    }

    // MARK: Keyboard

    /// Physical keys, not characters: on AZERTY the number row needs Shift to type digits.
    private static let digits: [UInt16: Int] = [
        29: 0, 18: 1, 19: 2, 20: 3, 21: 4, 23: 5, 22: 6, 26: 7, 28: 8, 25: 9,
        82: 0, 83: 1, 84: 2, 85: 3, 86: 4, 87: 5, 88: 6, 89: 7, 91: 8, 92: 9,
    ]

    private func handleKey(_ event: NSEvent) -> Bool {
        guard event.window === window,
              event.modifierFlags.isDisjoint(with: [.command, .control, .option]) else { return false }
        switch event.keyCode {
        case 126, 124: model.setDelay(model.delay + 1)
        case 125, 123: model.setDelay(model.delay - 1)
        case 49: if !event.isARepeat { model.toggleLive() }
        case 53:
            guard window.styleMask.contains(.fullScreen) else { return false }
            window.toggleFullScreen(nil)
        default:
            guard let digit = Self.digits[event.keyCode] else { return false }
            model.setDelay(digit)
        }
        return true
    }

    // MARK: Menus

    private func makeMenu() -> NSMenu {
        let app = NSMenu()
        app.addItem(withTitle: "About Reflet",
                    action: #selector(NSApplication.orderFrontStandardAboutPanel(_:)), keyEquivalent: "")
        app.addItem(.separator())
        app.addItem(withTitle: "Hide Reflet", action: #selector(NSApplication.hide(_:)), keyEquivalent: "h")
        app.addItem(withTitle: "Quit Reflet", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")

        cameraMenu.delegate = self

        let view = NSMenu(title: "Window")
        let fullScreen = view.addItem(withTitle: "Toggle Full Screen",
                                      action: #selector(NSWindow.toggleFullScreen(_:)), keyEquivalent: "f")
        fullScreen.keyEquivalentModifierMask = [.command, .control]
        view.addItem(withTitle: "Close", action: #selector(NSWindow.performClose(_:)), keyEquivalent: "w")

        let main = NSMenu()
        for menu in [app, cameraMenu, view] {
            let item = NSMenuItem(title: menu.title, action: nil, keyEquivalent: "")
            item.submenu = menu
            main.addItem(item)
        }
        return main
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        let selected = Camera.selectedDevice()?.uniqueID
        for device in Camera.devices() {
            let item = menu.addItem(withTitle: device.localizedName,
                                    action: #selector(chooseCamera(_:)), keyEquivalent: "")
            item.target = self
            item.representedObject = device.uniqueID
            item.state = device.uniqueID == selected ? .on : .off
        }
    }

    @objc private func chooseCamera(_ item: NSMenuItem) {
        if let id = item.representedObject as? String { camera.select(id: id) }
    }
}
