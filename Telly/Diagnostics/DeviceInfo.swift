import Foundation
import UIKit

/// The app / OS / device facts a diagnostics report opens with. The formatter
/// is pure (unit-tested); `current` reads the running bundle and `UIDevice`
/// (UIKit exists on iOS and tvOS alike).
struct DeviceInfo: Equatable {
    let appVersion: String
    let os: String
    let model: String

    /// The running app's facts — the only non-pure line in this type.
    static var current: DeviceInfo {
        let device = UIDevice.current
        return DeviceInfo(appVersion: AboutInfo.version,
                          os: "\(device.systemName) \(device.systemVersion)",
                          model: Self.machine() ?? device.model)
    }

    /// The hardware identifier (`iPhone17,1`, `AppleTV14,1`), or nil when unknown.
    static func machine() -> String? {
        var system = utsname()
        uname(&system)
        let name = withUnsafeBytes(of: &system.machine) { bytes in
            String(decoding: bytes.prefix { $0 != 0 }, as: UTF8.self)
        }
        return name.isEmpty ? nil : name
    }
}
