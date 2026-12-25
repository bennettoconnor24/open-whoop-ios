# OpenWhoop (iOS — WHOOP 5.0 Direct BLE)

Local-first iOS SwiftUI app for **WHOOP 5.0** over direct Bluetooth (no WHOOP cloud or subscription), built from published permissive open-source sources (`satayutata/geniemax-core` MIT and `eugenehp/whoop-rs` Apache-2.0 protocol documentation).

## Features
- **Direct WHOOP 5.0 CoreBluetooth (`WhoopBLEManager`)**: Connects to both the custom `fd4b0001-...` GATT service (V5 framing, CRC16-Modbus/CRC32, `CLIENT_HELLO`, realtime HR, 1Hz history, IMU, 25Hz PPG) and the unbonded Bluetooth SIG Heart Rate (`0x180D` / `0x2A37`), Battery (`0x180F`), and Device Info (`0x180A`) services.
- **Latest Firmware (50.43.1.0+) Aware**: Automatically detects token-gated firmware and keeps unbonded standard BLE Heart Rate & RR intervals (`0x180D`) active while surfacing diagnostics.
- **Today Dashboard**: Recovery, Sleep, and Day Strain (0–21) rings, live HR/HRV (RMSSD), Strain Target, and Health Monitor vitals.
- **Healthspan (WHOOP Age & Pace of Aging)**: 9-metric effective-age model based on the WHOOP 2025 Healthspan White Paper (6-month WHOOP Age + 30-day Pace of Aging from `-1.0x` to `3.0x`).
- **Blood Pressure Insights**: 3-reading arm-cuff calibration workflow, Apple HealthKit cuff import/export, and daily systolic/diastolic wellness range estimates.
- **Coach Tito**: French Bulldog trainer that explains your sleep, workout, training plan, and WHOOP Age, all on-device.
- **Demo Mode**: 180-day sample history enabled by default so every view works immediately before pairing hardware.

## Build & Run on Your iPhone (macOS + Xcode)
```bash
brew install xcodegen
xcodegen generate
open OpenWhoop.xcodeproj
```
1. Select the **OpenWhoop** target. Under **Signing & Capabilities**, pick your own team (a free Apple ID works) and change the bundle identifier to something unique.
2. Connect your iPhone (CoreBluetooth requires a physical device; Demo Mode runs in the iOS Simulator).
3. Press **Run** in Xcode, then open the **Strap** tab to scan and pair your WHOOP 5.0.

Apps signed with a free Apple ID stop opening after 7 days; run the app from Xcode again to renew it.

> **Status:** tested in the iOS Simulator with demo data. Pairing with a real WHOOP 5.0 strap has not been tested yet.

## Run Core Unit Tests (macOS / Linux with Swift)
```bash
swift test
```

## Attribution & Disclaimer
See `THIRD_PARTY_NOTICES.md` and `LICENSE` (MIT). Not affiliated with WHOOP, Inc. Blood pressure insights and physiological metrics are wellness estimates, not medical advice or diagnosis.
