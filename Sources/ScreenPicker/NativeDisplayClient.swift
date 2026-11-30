import CoreGraphics
import Darwin
import Foundation
import ScreenPickerCore

struct NativeDisplayClient {
    private typealias ConfigureDisplayEnabled = @convention(c) (
        CGDisplayConfigRef,
        CGDirectDisplayID,
        Bool
    ) -> CGError

    private static let skyLightFrameworkPath =
        "/System/Library/PrivateFrameworks/SkyLight.framework/SkyLight"

    var isAvailable: Bool {
        (try? configureDisplayEnabledFunction()) != nil
    }

    func listDisplays() throws -> [DisplayInfo] {
        try onlineDisplayIDs().map(displayInfo(for:))
    }

    func setDisplay(_ identifier: String, enabled: Bool) throws {
        let displayID = try displayID(for: identifier)
        let currentlyEnabled = isDisplayEnabled(displayID)

        guard currentlyEnabled != enabled else {
            return
        }

        let configureDisplayEnabled = try configureDisplayEnabledFunction()
        var configuration: CGDisplayConfigRef?
        let beginStatus = CGBeginDisplayConfiguration(&configuration)
        guard beginStatus == .success, let configuration else {
            throw NativeDisplayError.configurationStartFailed(beginStatus)
        }

        let configureStatus = configureDisplayEnabled(configuration, displayID, enabled)
        guard configureStatus == .success else {
            CGCancelDisplayConfiguration(configuration)
            throw NativeDisplayError.configurationFailed(configureStatus)
        }

        let completeStatus = CGCompleteDisplayConfiguration(configuration, .permanently)
        guard completeStatus == .success else {
            throw NativeDisplayError.configurationCommitFailed(completeStatus)
        }
    }

    private func onlineDisplayIDs() throws -> [CGDirectDisplayID] {
        var displayCount: CGDisplayCount = 0
        let countStatus = CGGetOnlineDisplayList(0, nil, &displayCount)
        guard countStatus == .success else {
            throw NativeDisplayError.displayListFailed(countStatus)
        }

        guard displayCount > 0 else {
            return []
        }

        var displayIDs = [CGDirectDisplayID](repeating: 0, count: Int(displayCount))
        let listStatus = CGGetOnlineDisplayList(displayCount, &displayIDs, &displayCount)
        guard listStatus == .success else {
            throw NativeDisplayError.displayListFailed(listStatus)
        }

        return Array(displayIDs.prefix(Int(displayCount)))
    }

    private func displayID(for identifier: String) throws -> CGDirectDisplayID {
        guard identifier.hasPrefix("display-") else {
            throw NativeDisplayError.displayNotFound(identifier)
        }

        let rawDisplayID = String(identifier.dropFirst("display-".count))
        guard let displayID = CGDirectDisplayID(rawDisplayID) else {
            throw NativeDisplayError.displayNotFound(identifier)
        }

        // A disabled display can disappear from CGGetOnlineDisplayList while
        // its contextual ID remains valid for re-enabling it.
        return displayID
    }

    private func displayInfo(for displayID: CGDirectDisplayID) throws -> DisplayInfo {
        let identifier = "display-\(displayID)"
        let isBuiltIn = CGDisplayIsBuiltin(displayID) != 0
        let serialNumber = CGDisplaySerialNumber(displayID)
        let serialID = serialNumber == 0 ? nil : "s\(serialNumber)"
        let typeDescription = isBuiltIn
            ? "MacBook built in screen"
            : externalDisplayDescription(for: displayID)
        let isEnabled = isDisplayEnabled(displayID)

        return DisplayInfo(
            identifier: identifier,
            serialID: serialID,
            typeDescription: typeDescription,
            isBuiltIn: isBuiltIn,
            isEnabled: isEnabled
        )
    }

    private func isDisplayEnabled(_ displayID: CGDirectDisplayID) -> Bool {
        CGDisplayIsActive(displayID) != 0 || CGDisplayIsInMirrorSet(displayID) != 0
    }

    private func externalDisplayDescription(for displayID: CGDirectDisplayID) -> String {
        let size = CGDisplayScreenSize(displayID)
        let diagonalInches = sqrt((size.width * size.width) + (size.height * size.height)) / 25.4
        let roundedDiagonal = Int(diagonalInches.rounded())

        if roundedDiagonal > 0 {
            return "\(roundedDiagonal) inch external screen"
        }

        return "External display"
    }

    private func configureDisplayEnabledFunction() throws -> ConfigureDisplayEnabled {
        guard let framework = dlopen(Self.skyLightFrameworkPath, RTLD_LAZY) else {
            throw NativeDisplayError.privateAPIUnavailable(dynamicLoaderError())
        }

        guard let symbol = dlsym(framework, "CGSConfigureDisplayEnabled") else {
            throw NativeDisplayError.privateAPIUnavailable(dynamicLoaderError())
        }

        return unsafeBitCast(symbol, to: ConfigureDisplayEnabled.self)
    }

    private func dynamicLoaderError() -> String {
        guard let error = dlerror() else {
            return "The display configuration symbol was not found."
        }

        return String(cString: error)
    }
}

enum NativeDisplayError: LocalizedError {
    case displayListFailed(CGError)
    case displayNotFound(String)
    case privateAPIUnavailable(String)
    case configurationStartFailed(CGError)
    case configurationFailed(CGError)
    case configurationCommitFailed(CGError)
    case configurationTimedOut(expectedEnabled: Bool)

    var errorDescription: String? {
        switch self {
        case let .displayListFailed(error):
            return "macOS could not enumerate the connected displays: \(error)."
        case let .displayNotFound(identifier):
            return "The selected display is no longer connected (\(identifier))."
        case let .privateAPIUnavailable(message):
            return "macOS's display configuration service is unavailable: \(message)"
        case let .configurationStartFailed(error):
            return "macOS could not begin a display configuration: \(error)."
        case let .configurationFailed(error):
            return "macOS rejected the display enable/disable request: \(error)."
        case let .configurationCommitFailed(error):
            return "macOS could not commit the display configuration: \(error)."
        case let .configurationTimedOut(expectedEnabled):
            let state = expectedEnabled ? "enabled" : "disabled"
            return "macOS did not report the display as \(state) within a few seconds."
        }
    }
}
