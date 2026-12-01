import Testing
@testable import Telly

/// The device facts: the running values are non-empty and the machine
/// identifier reads from `uname` (a simulator reports the host's arch or an
/// Apple model, never blank).
struct DeviceInfoTests {
    @Test func currentReportsNonEmptyFacts() {
        let info = DeviceInfo.current
        #expect(!info.appVersion.isEmpty && !info.os.isEmpty && !info.model.isEmpty)
        #expect(info.os.contains(" "))
    }

    @Test func machineIdentifierIsReadable() {
        let machine = DeviceInfo.machine()
        #expect(machine != nil && machine?.isEmpty == false)
    }
}
