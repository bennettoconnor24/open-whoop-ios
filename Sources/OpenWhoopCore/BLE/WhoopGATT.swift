import Foundation

/// Published WHOOP 5.0 / MG BLE GATT topology and command opcodes.
/// Sources: eugenehp/whoop-rs (Apache-2.0) and satayutata/geniemax-core (MIT).
public enum WhoopGATT {
    // MARK: - WHOOP 5.0 / MG Custom Service (fd4b)
    public static let whoop5ServiceUUID = "FD4B0001-CCE1-4033-93CE-002D5875F58A"
    public static let whoop5CommandUUID = "FD4B0002-CCE1-4033-93CE-002D5875F58A"
    public static let whoop5NotifyUUIDs: [String] = [
        "FD4B0003-CCE1-4033-93CE-002D5875F58A",
        "FD4B0004-CCE1-4033-93CE-002D5875F58A",
        "FD4B0005-CCE1-4033-93CE-002D5875F58A",
        "FD4B0007-CCE1-4033-93CE-002D5875F58A",
    ]

    // MARK: - Standard Bluetooth SIG Services (work unbonded on WHOOP 5.0)
    public static let heartRateServiceUUID = "180D"
    public static let heartRateMeasurementUUID = "2A37"

    public static let batteryServiceUUID = "180F"
    public static let batteryLevelUUID = "2A19"

    public static let deviceInfoServiceUUID = "180A"
    public static let modelNumberUUID = "2A24"
    public static let serialNumberUUID = "2A25"
    public static let firmwareRevisionUUID = "2A26"
    public static let hardwareRevisionUUID = "2A27"

    /// Verbatim 16-byte CLIENT_HELLO frame for WHOOP 5.0 / MG (type 35, cmd 145 GET_HELLO, rev 1).
    public static let clientHelloFrame: [UInt8] = [
        0xAA, 0x01, 0x08, 0x00, 0x00, 0x01, 0xE6, 0x71,
        0x23, 0x01, 0x91, 0x01, 0x36, 0x3E, 0x5C, 0x8D,
    ]

    // MARK: - Safe Read-Only / Telemetry Command Opcodes
    public enum Command: UInt8, Sendable {
        case linkValid = 1
        case toggleRealtimeHR = 3
        case abortHistoricalTransmits = 20
        case sendHistoricalData = 22
        case historicalDataResult = 23
        case getBatteryLevel = 26
        case getDataRange = 34
        case getHello = 145
    }

    /// Detects whether a WHOOP 5.0 firmware string is in the 50.43.1.0+ range
    /// reported to enforce WHOOP-signed membership tokens on proprietary BLE streams.
    public static func isTokenGatedFirmware(_ firmwareVersion: String) -> Bool {
        let parts = firmwareVersion
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .split(separator: ".")
            .compactMap { Int($0) }
        guard parts.count >= 3 else { return false }
        let major = parts[0], minor = parts[1], patch = parts[2]
        if major > 50 { return true }
        if major == 50 && minor > 43 { return true }
        if major == 50 && minor == 43 && patch >= 1 { return true }
        return false
    }
}
