import CoreBluetooth
import Foundation
import OpenWhoopCore

public struct DiscoveredStrap: Identifiable, Equatable {
    public let id: UUID
    public let name: String
    public let rssi: Int
    public let advertisesWhoop5: Bool
}

public enum StrapConnectionState: Equatable {
    case bluetoothUnavailable(String)
    case idle
    case scanning
    case connecting(String)
    case connected(String)
    case error(String)

    public var label: String {
        switch self {
        case .bluetoothUnavailable(let reason): return "Bluetooth: \(reason)"
        case .idle: return "Disconnected"
        case .scanning: return "Scanning for WHOOP 5.0..."
        case .connecting(let name): return "Connecting to \(name)..."
        case .connected(let name): return "Connected: \(name)"
        case .error(let msg): return "Error: \(msg)"
        }
    }
}

/// Native iOS CoreBluetooth manager for WHOOP 5.0 / MG straps.
/// Connects to both the proprietary `fd4b` service and the unbonded Bluetooth SIG
/// Heart Rate (`180D`), Battery (`180F`), and Device Info (`180A`) services.
@MainActor
public final class WhoopBLEManager: NSObject, ObservableObject {
    @Published public var connectionState: StrapConnectionState = .idle
    @Published public var discoveredStraps: [DiscoveredStrap] = []

    // Device Info & Diagnostics
    @Published public var modelNumber: String?
    @Published public var serialNumber: String?
    @Published public var firmwareRevision: String?
    @Published public var hardwareRevision: String?
    @Published public var batteryPercent: Int?
    @Published public var isTokenGatedFirmware: Bool = false
    @Published public var proprietaryStreamActive: Bool = false
    @Published public var standardHRStreamActive: Bool = false

    // Live Telemetry
    @Published public var liveHeartRate: Int?
    @Published public var latestRRIntervalsMs: [Double] = []
    @Published public var latestSkinTempC: Double?
    @Published public var latestRespRate: Double?
    @Published public var latestPPGSamples: [UInt32] = []
    @Published public var decodedFrameCount: Int = 0
    @Published public var diagnosticLog: [String] = []

    /// Callbacks for AppState ingestion
    public var onHeartRateSample: ((StandardHeartRateSample) -> Void)?
    public var onWhoopRecord: ((WhoopRecord) -> Void)?

    private var central: CBCentralManager!
    private var peripheralsById: [UUID: CBPeripheral] = [:]
    private var activePeripheral: CBPeripheral?
    private var commandCharacteristic: CBCharacteristic?
    private var sequence: UInt8 = 1
    private var accumulators: [CBUUID: WhoopFrameAccum] = [:]

    private let whoop5ServiceUUID = CBUUID(string: WhoopGATT.whoop5ServiceUUID)
    private let whoop5CommandUUID = CBUUID(string: WhoopGATT.whoop5CommandUUID)
    private let whoop5NotifyUUIDs = Set(WhoopGATT.whoop5NotifyUUIDs.map { CBUUID(string: $0) })
    private let hrServiceUUID = CBUUID(string: WhoopGATT.heartRateServiceUUID)
    private let hrMeasurementUUID = CBUUID(string: WhoopGATT.heartRateMeasurementUUID)
    private let batteryServiceUUID = CBUUID(string: WhoopGATT.batteryServiceUUID)
    private let batteryLevelUUID = CBUUID(string: WhoopGATT.batteryLevelUUID)
    private let deviceInfoServiceUUID = CBUUID(string: WhoopGATT.deviceInfoServiceUUID)

    public override init() {
        super.init()
        self.central = CBCentralManager(delegate: self, queue: nil)
    }

    public func startScanning() {
        guard central.state == .poweredOn else {
            connectionState = .bluetoothUnavailable("Turn on Bluetooth in Settings")
            return
        }
        discoveredStraps.removeAll()
        peripheralsById.removeAll()
        connectionState = .scanning
        log("Scanning for WHOOP 5.0 (fd4b) and SIG Heart Rate (180D)...")
        central.scanForPeripherals(
            withServices: [whoop5ServiceUUID, hrServiceUUID],
            options: [CBCentralManagerScanOptionAllowDuplicatesKey: false]
        )
    }

    public func stopScanning() {
        central.stopScan()
        if case .scanning = connectionState {
            connectionState = .idle
        }
    }

    public func connect(to strap: DiscoveredStrap) {
        guard let peripheral = peripheralsById[strap.id] else { return }
        stopScanning()
        activePeripheral = peripheral
        peripheral.delegate = self
        connectionState = .connecting(strap.name)
        log("Connecting to \(strap.name)...")
        central.connect(peripheral, options: nil)
    }

    public func disconnect() {
        if let peripheral = activePeripheral {
            central.cancelPeripheralConnection(peripheral)
        }
        resetSession()
        connectionState = .idle
    }

    public func requestHistoricalSync() {
        sendCommand(.getDataRange, data: [0x01])
        sendCommand(.sendHistoricalData, data: [0x01])
        log("Requested WHOOP 5.0 data range & historical offload")
    }

    public func toggleProprietaryRealtimeHR(_ enabled: Bool) {
        sendCommand(.toggleRealtimeHR, data: [enabled ? 0x01 : 0x00])
        log("Sent ToggleRealtimeHR(\(enabled))")
    }

    private func sendClientHello() {
        guard let peripheral = activePeripheral, let char = commandCharacteristic else { return }
        let data = Data(WhoopGATT.clientHelloFrame)
        peripheral.writeValue(data, for: char, type: .withResponse)
        log("Sent WHOOP 5.0 CLIENT_HELLO (16 bytes)")
    }

    private func sendCommand(_ command: WhoopGATT.Command, data: [UInt8] = []) {
        guard let peripheral = activePeripheral, let char = commandCharacteristic else { return }
        sequence = sequence &+ 1
        let frame = WhoopFrame.build(seq: sequence, command: command, data: data)
        peripheral.writeValue(Data(frame), for: char, type: .withResponse)
    }

    private func resetSession() {
        activePeripheral = nil
        commandCharacteristic = nil
        accumulators.removeAll()
        proprietaryStreamActive = false
        standardHRStreamActive = false
    }

    private func log(_ message: String) {
        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm:ss"
        let line = "[\(formatter.string(from: Date()))] \(message)"
        diagnosticLog.insert(line, at: 0)
        if diagnosticLog.count > 40 {
            diagnosticLog.removeLast()
        }
    }
}

// MARK: - CBCentralManagerDelegate
extension WhoopBLEManager: CBCentralManagerDelegate {
    nonisolated public func centralManagerDidUpdateState(_ central: CBCentralManager) {
        let state = central.state
        Task { @MainActor in
            switch state {
            case .poweredOn:
                if case .bluetoothUnavailable = connectionState {
                    connectionState = .idle
                }
            case .poweredOff:
                connectionState = .bluetoothUnavailable("Powered Off")
            case .unauthorized:
                connectionState = .bluetoothUnavailable("Permission Denied")
            case .unsupported:
                connectionState = .bluetoothUnavailable("Unsupported (Use Real iPhone)")
            default:
                connectionState = .bluetoothUnavailable("Initializing")
            }
        }
    }

    nonisolated public func centralManager(
        _ central: CBCentralManager,
        didDiscover peripheral: CBPeripheral,
        advertisementData: [String: Any],
        rssi RSSI: NSNumber
    ) {
        let name = peripheral.name ?? (advertisementData[CBAdvertisementDataLocalNameKey] as? String) ?? "WHOOP Strap"
        let serviceUUIDs = advertisementData[CBAdvertisementDataServiceUUIDsKey] as? [CBUUID] ?? []
        let hasWhoop5 = serviceUUIDs.contains(CBUUID(string: WhoopGATT.whoop5ServiceUUID))
        let id = peripheral.identifier
        let rssiVal = RSSI.intValue

        Task { @MainActor in
            peripheralsById[id] = peripheral
            let strap = DiscoveredStrap(id: id, name: name, rssi: rssiVal, advertisesWhoop5: hasWhoop5)
            if let idx = discoveredStraps.firstIndex(where: { $0.id == id }) {
                discoveredStraps[idx] = strap
            } else {
                discoveredStraps.append(strap)
            }
        }
    }

    nonisolated public func centralManager(_ central: CBCentralManager, didConnect peripheral: CBPeripheral) {
        let name = peripheral.name ?? "WHOOP 5.0"
        Task { @MainActor in
            connectionState = .connected(name)
            log("Connected to \(name). Discovering GATT services...")
            peripheral.discoverServices([
                whoop5ServiceUUID,
                hrServiceUUID,
                batteryServiceUUID,
                deviceInfoServiceUUID,
            ])
        }
    }

    nonisolated public func centralManager(_ central: CBCentralManager, didFailToConnect peripheral: CBPeripheral, error: Error?) {
        let msg = error?.localizedDescription ?? "Connection failed"
        Task { @MainActor in
            connectionState = .error(msg)
            log("Connection failed: \(msg)")
        }
    }

    nonisolated public func centralManager(_ central: CBCentralManager, didDisconnectPeripheral peripheral: CBPeripheral, error: Error?) {
        let reason = error?.localizedDescription ?? "Disconnected"
        Task { @MainActor in
            resetSession()
            connectionState = .idle
            log("Disconnected: \(reason)")
        }
    }
}

// MARK: - CBPeripheralDelegate
extension WhoopBLEManager: CBPeripheralDelegate {
    nonisolated public func peripheral(_ peripheral: CBPeripheral, didDiscoverServices error: Error?) {
        guard let services = peripheral.services else { return }
        Task { @MainActor in
            for service in services {
                log("Service discovered: \(service.uuid.uuidString)")
                peripheral.discoverCharacteristics(nil, for: service)
            }
        }
    }

    nonisolated public func peripheral(_ peripheral: CBPeripheral, didDiscoverCharacteristicsFor service: CBService, error: Error?) {
        guard let characteristics = service.characteristics else { return }
        Task { @MainActor in
            for char in characteristics {
                let uuid = char.uuid
                if uuid == whoop5CommandUUID {
                    commandCharacteristic = char
                    sendClientHello()
                    toggleProprietaryRealtimeHR(true)
                    sendCommand(.getBatteryLevel, data: [0x01])
                    sendCommand(.getDataRange, data: [0x01])
                } else if whoop5NotifyUUIDs.contains(uuid) {
                    accumulators[uuid] = WhoopFrameAccum()
                    peripheral.setNotifyValue(true, for: char)
                } else if uuid == hrMeasurementUUID {
                    peripheral.setNotifyValue(true, for: char)
                    log("Subscribed to unbonded SIG Heart Rate (0x2A37)")
                } else if uuid == batteryLevelUUID
                    || uuid == CBUUID(string: WhoopGATT.modelNumberUUID)
                    || uuid == CBUUID(string: WhoopGATT.serialNumberUUID)
                    || uuid == CBUUID(string: WhoopGATT.firmwareRevisionUUID)
                    || uuid == CBUUID(string: WhoopGATT.hardwareRevisionUUID) {
                    peripheral.readValue(for: char)
                }
            }
        }
    }

    nonisolated public func peripheral(_ peripheral: CBPeripheral, didUpdateValueFor characteristic: CBCharacteristic, error: Error?) {
        guard error == nil, let value = characteristic.value else { return }
        let bytes = [UInt8](value)
        let uuid = characteristic.uuid

        Task { @MainActor in
            if uuid == hrMeasurementUUID {
                if let sample = WhoopDecode.decodeStandardHeartRate(bytes) {
                    standardHRStreamActive = true
                    liveHeartRate = sample.bpm
                    if !sample.rrIntervalsMs.isEmpty {
                        latestRRIntervalsMs.append(contentsOf: sample.rrIntervalsMs)
                        if latestRRIntervalsMs.count > 120 {
                            latestRRIntervalsMs.removeFirst(latestRRIntervalsMs.count - 120)
                        }
                    }
                    onHeartRateSample?(sample)
                }
                return
            }

            if uuid == batteryLevelUUID, let pct = bytes.first {
                batteryPercent = Int(pct)
                return
            }

            if uuid == CBUUID(string: WhoopGATT.modelNumberUUID) {
                modelNumber = String(bytes: bytes, encoding: .utf8)
                return
            }
            if uuid == CBUUID(string: WhoopGATT.serialNumberUUID) {
                serialNumber = String(bytes: bytes, encoding: .utf8)
                return
            }
            if uuid == CBUUID(string: WhoopGATT.hardwareRevisionUUID) {
                hardwareRevision = String(bytes: bytes, encoding: .utf8)
                return
            }
            if uuid == CBUUID(string: WhoopGATT.firmwareRevisionUUID) {
                let fw = String(bytes: bytes, encoding: .utf8) ?? ""
                firmwareRevision = fw
                isTokenGatedFirmware = WhoopGATT.isTokenGatedFirmware(fw)
                if isTokenGatedFirmware {
                    log("Firmware \(fw) detected (50.43.1.0+): proprietary history may be token-gated; SIG 0x180D HR/RR active")
                } else {
                    log("Firmware \(fw) detected")
                }
                return
            }

            if whoop5NotifyUUIDs.contains(uuid) {
                let acc = accumulators[uuid] ?? WhoopFrameAccum()
                accumulators[uuid] = acc
                let frames = acc.feed(bytes)
                for frame in frames {
                    guard let record = WhoopDecode.decode(frame) else { continue }
                    decodedFrameCount += 1
                    proprietaryStreamActive = true
                    switch record {
                    case .realtimeHR(let hr):
                        if hr > 0 { liveHeartRate = hr }
                    case .history1Hz(let tempC, let hr, let resp, _):
                        if hr > 0 { liveHeartRate = hr }
                        if tempC > 25 && tempC < 43 { latestSkinTempC = tempC }
                        if resp > 4 && resp < 45 { latestRespRate = Double(resp) }
                    case .opticalPPG(let samples):
                        latestPPGSamples = samples
                    case .dataRange(let head, let watermark):
                        log("Strap history range: head=\(head) watermark=\(watermark)")
                    case .imu, .other:
                        break
                    }
                    onWhoopRecord?(record)
                }
            }
        }
    }
}
