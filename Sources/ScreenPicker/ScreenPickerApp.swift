import AppKit
import ScreenPickerCore

@main
@MainActor
struct ScreenPickerApp {
    static func main() {
        let application = NSApplication.shared
        let delegate = AppDelegate()
        application.delegate = delegate
        application.setActivationPolicy(.accessory)
        application.run()
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private let displayConfiguration = NativeDisplayClient()
    private let targetDisplayKey = "targetDisplayID"

    private var statusItem: NSStatusItem!
    private var displays: [DisplayInfo] = []
    private var lastError: Error?
    private var operationInProgress = false

    private var targetDisplayID: String? {
        get {
            UserDefaults.standard.string(forKey: targetDisplayKey)
        }
        set {
            UserDefaults.standard.set(newValue, forKey: targetDisplayKey)
        }
    }

    private var targetDisplay: DisplayInfo? {
        guard let targetDisplayID else {
            return nil
        }

        return displays.first { $0.identifier == targetDisplayID }
    }

    private var externalDisplays: [DisplayInfo] {
        displays.filter { !$0.isBuiltIn }
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        statusItem.button?.image = NSImage(
            systemSymbolName: "rectangle.on.rectangle",
            accessibilityDescription: "Display controls"
        )
        statusItem.button?.image?.isTemplate = true
        refreshDisplays()
        statusItem.menu = makeMenu()
    }

    func menuWillOpen(_ menu: NSMenu) {
        refreshDisplays()
        replaceMenuItems(in: menu)
    }

    @objc
    private func toggleTarget() {
        guard !operationInProgress, let targetDisplayID else {
            showAlert(
                title: "No external display selected",
                message: "Choose an external display from the Target display submenu first."
            )
            return
        }

        let shouldEnable = !(targetDisplay?.isEnabled ?? false)
        operationInProgress = true
        replaceMenuItems(in: statusItem.menu)

        do {
            try displayConfiguration.setDisplay(targetDisplayID, enabled: shouldEnable)
            waitForDisplayState(
                identifier: targetDisplayID,
                enabled: shouldEnable,
                attempt: 0
            )
        } catch {
            operationInProgress = false
            lastError = error
            showAlert(title: "Could not change display", message: error.localizedDescription)
            updateStatusItem()
            replaceMenuItems(in: statusItem.menu)
        }
    }

    @objc
    private func selectTarget(_ sender: NSMenuItem) {
        guard let identifier = sender.representedObject as? String else {
            return
        }

        targetDisplayID = identifier
        lastError = nil
        updateStatusItem()
        replaceMenuItems(in: statusItem.menu)
    }

    @objc
    private func refreshMenu() {
        refreshDisplays()
        replaceMenuItems(in: statusItem.menu)
    }

    @objc
    private func showAbout() {
        showAlert(
            title: "About ScreenPicker",
            message: "ScreenPicker uses macOS's display configuration service directly. No external command-line tool is required."
        )
    }

    @objc
    private func quit() {
        NSApplication.shared.terminate(nil)
    }

    private func refreshDisplays() {
        do {
            displays = try displayConfiguration.listDisplays()
            lastError = nil

            if targetDisplayID == nil {
                targetDisplayID = externalDisplays.first?.identifier
            }
        } catch {
            displays = []
            lastError = error
        }

        updateStatusItem()
    }

    private func waitForDisplayState(identifier: String, enabled: Bool, attempt: Int) {
        refreshDisplays()

        let reachedRequestedState = enabled
            ? targetDisplay?.isEnabled == true
            : targetDisplay?.isEnabled != true

        if reachedRequestedState {
            operationInProgress = false
            replaceMenuItems(in: statusItem.menu)
            return
        }

        if attempt >= 30 {
            operationInProgress = false
            lastError = NativeDisplayError.configurationTimedOut(expectedEnabled: enabled)
            updateStatusItem()
            replaceMenuItems(in: statusItem.menu)
            showAlert(title: "Display state did not settle", message: lastError?.localizedDescription ?? "")
            return
        }

        Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: 100_000_000)
            guard let self else {
                return
            }

            self.waitForDisplayState(
                identifier: identifier,
                enabled: enabled,
                attempt: attempt + 1
            )
        }
    }

    private func updateStatusItem() {
        guard let button = statusItem?.button else {
            return
        }

        let status: String
        if let targetDisplay {
            status = targetDisplay.isEnabled ? "enabled" : "disabled"
            button.toolTip = "\(targetDisplay.displayName): \(status)"
        } else if targetDisplayID != nil {
            status = "unavailable"
            button.toolTip = "Saved external display is unavailable"
        } else if displayConfiguration.isAvailable {
            status = "no external display"
            button.toolTip = "No external display found"
        } else {
            status = "setup required"
            button.toolTip = "Native display controls are unavailable"
        }

        button.image?.isTemplate = true
        button.title = ""
        button.setAccessibilityLabel("Display controls: \(status)")
    }

    private func makeMenu() -> NSMenu {
        let menu = NSMenu()
        menu.delegate = self
        menu.autoenablesItems = false

        if let targetDisplay {
            let actionTitle: String
            if operationInProgress {
                actionTitle = "Updating display..."
            } else {
                actionTitle = targetDisplay.isEnabled
                    ? "Disable \(targetDisplay.displayName)"
                    : "Enable \(targetDisplay.displayName)"
            }
            let toggleItem = NSMenuItem(
                title: actionTitle,
                action: #selector(toggleTarget),
                keyEquivalent: ""
            )
            toggleItem.target = self
            toggleItem.isEnabled = displayConfiguration.isAvailable && !operationInProgress
            menu.addItem(toggleItem)
        } else if targetDisplayID != nil {
            let toggleItem = NSMenuItem(
                title: operationInProgress ? "Updating display..." : "Enable saved display",
                action: #selector(toggleTarget),
                keyEquivalent: ""
            )
            toggleItem.target = self
            toggleItem.isEnabled = displayConfiguration.isAvailable && !operationInProgress
            menu.addItem(toggleItem)
        } else {
            let noDisplayItem = NSMenuItem(
                title: displayConfiguration.isAvailable
                    ? "No external display found"
                    : "Native display controls unavailable",
                action: nil,
                keyEquivalent: ""
            )
            noDisplayItem.isEnabled = false
            menu.addItem(noDisplayItem)
        }

        let targetMenuItem = NSMenuItem(title: "Target display", action: nil, keyEquivalent: "")
        targetMenuItem.submenu = makeTargetMenu()
        menu.addItem(targetMenuItem)

        if let lastError {
            let errorItem = NSMenuItem(title: lastError.localizedDescription, action: nil, keyEquivalent: "")
            errorItem.isEnabled = false
            menu.addItem(errorItem)
        }

        menu.addItem(.separator())

        let refreshItem = NSMenuItem(
            title: "Refresh displays",
            action: #selector(refreshMenu),
            keyEquivalent: "r"
        )
        refreshItem.target = self
        menu.addItem(refreshItem)

        let aboutItem = NSMenuItem(
            title: "About ScreenPicker",
            action: #selector(showAbout),
            keyEquivalent: ""
        )
        aboutItem.target = self
        menu.addItem(aboutItem)

        menu.addItem(.separator())

        let quitItem = NSMenuItem(title: "Quit ScreenPicker", action: #selector(quit), keyEquivalent: "q")
        quitItem.target = self
        menu.addItem(quitItem)

        return menu
    }

    private func replaceMenuItems(in menu: NSMenu?) {
        guard let menu else {
            return
        }

        let updatedMenu = makeMenu()
        let items = updatedMenu.items
        menu.removeAllItems()

        for item in items {
            updatedMenu.removeItem(item)
            menu.addItem(item)
        }
    }

    private func makeTargetMenu() -> NSMenu {
        let menu = NSMenu()
        menu.autoenablesItems = false

        if externalDisplays.isEmpty {
            let item = NSMenuItem(
                title: targetDisplayID == nil ? "No external displays found" : "Saved display unavailable",
                action: nil,
                keyEquivalent: ""
            )
            item.isEnabled = false
            menu.addItem(item)
            return menu
        }

        for display in externalDisplays {
            let state = display.isEnabled ? "enabled" : "disabled"
            let item = NSMenuItem(
                title: "\(display.displayName) (\(state))",
                action: #selector(selectTarget),
                keyEquivalent: ""
            )
            item.target = self
            item.representedObject = display.identifier
            item.state = display.identifier == targetDisplayID ? .on : .off
            menu.addItem(item)
        }

        return menu
    }

    private func showAlert(title: String, message: String) {
        let alert = NSAlert()
        alert.alertStyle = .warning
        alert.messageText = title
        alert.informativeText = message
        alert.addButton(withTitle: "OK")
        alert.runModal()
    }
}
