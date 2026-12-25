import OpenWhoopCore
import SwiftUI

struct StrapBLEView: View {
    @EnvironmentObject var state: AppState

    var body: some View {
        NavigationStack {
            List {
                Section("WHOOP 5.0 Connection") {
                    HStack {
                        Text("Status")
                        Spacer()
                        Text(state.ble.connectionState.label)
                            .foregroundStyle(.secondary)
                    }

                    if case .connected = state.ble.connectionState {
                        Button("Request Historical Sync") {
                            state.ble.requestHistoricalSync()
                        }
                        Button("Disconnect", role: .destructive) {
                            state.ble.disconnect()
                        }
                    } else {
                        Button("Scan for WHOOP 5.0") {
                            state.ble.startScanning()
                        }
                    }
                }

                if !state.ble.discoveredStraps.isEmpty {
                    Section("Discovered Straps") {
                        ForEach(state.ble.discoveredStraps) { strap in
                            Button {
                                state.ble.connect(to: strap)
                            } label: {
                                HStack {
                                    VStack(alignment: .leading) {
                                        Text(strap.name)
                                            .font(.headline)
                                        Text(strap.advertisesWhoop5 ? "WHOOP 5.0 Service (fd4b)" : "Standard Heart Rate (0x180D)")
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                    }
                                    Spacer()
                                    Text("\(strap.rssi) dBm")
                                        .font(.caption.monospacedDigit())
                                        .foregroundStyle(.secondary)
                                }
                            }
                        }
                    }
                }

                Section("Strap Diagnostics") {
                    diagRow("Model", state.ble.modelNumber ?? "—")
                    diagRow("Serial", state.ble.serialNumber ?? "—")
                    diagRow("Firmware", state.ble.firmwareRevision ?? "—")
                    diagRow("Battery", state.ble.batteryPercent.map { "\($0)%" } ?? "—")
                    diagRow("SIG HR/RR Stream (0x180D)", state.ble.standardHRStreamActive ? "Active" : "Waiting")
                    diagRow("WHOOP 5.0 Custom Stream (fd4b)", state.ble.proprietaryStreamActive ? "Active (\(state.ble.decodedFrameCount) frames)" : "Waiting")

                    if state.ble.isTokenGatedFirmware {
                        VStack(alignment: .leading, spacing: 4) {
                            Label("Firmware 50.43.1.0+ Detected", systemImage: "exclamationmark.triangle.fill")
                                .font(.caption.bold())
                                .foregroundStyle(.orange)
                            Text("Latest WHOOP 5.0 firmware may gate proprietary history/sensor streams without a WHOOP-signed token. Unbonded standard BLE Heart Rate & RR intervals (0x180D) remain active.")
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        }
                        .padding(.vertical, 4)
                    }
                }

                Section("App Mode") {
                    Toggle("Demo Mode (180-Day Sample History)", isOn: $state.demoModeEnabled)
                }

                if !state.ble.diagnosticLog.isEmpty {
                    Section("BLE Log") {
                        ForEach(state.ble.diagnosticLog.prefix(12), id: \.self) { line in
                            Text(line)
                                .font(.caption2.monospaced())
                                .foregroundStyle(.secondary)
                        }
                    }
                }
            }
            .navigationTitle("WHOOP 5.0 Strap")
        }
    }

    private func diagRow(_ title: String, _ value: String) -> some View {
        HStack {
            Text(title)
            Spacer()
            Text(value)
                .foregroundStyle(.secondary)
                .monospacedDigit()
        }
    }
}
