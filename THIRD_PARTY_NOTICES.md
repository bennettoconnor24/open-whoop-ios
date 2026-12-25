# Third-Party Notices

This project builds on published open-source research and permissively licensed code:

## 1. GenieMax Core (`satayutata/geniemax-core`)
- **Repository:** https://github.com/satayutata/geniemax-core
- **License:** MIT License
- **Used for:** WHOOP 5.0 V5 frame builder (`WhoopFrame`), frame reassembler (`Accum`), binary sensor frame decoder (`WhoopDecode`), and deterministic health-analytics formulas (HRV RMSSD/SDNN, Banister TRIMP strain, composite Recovery, Karvonen HR zones, Uth VO2max, sleep need).

## 2. whoop-rs (`eugenehp/whoop-rs`)
- **Repository:** https://github.com/eugenehp/whoop-rs
- **License:** Apache License 2.0
- **Used for:** Published WHOOP 5.0 / MG BLE GATT service & characteristic UUIDs (`fd4b0001-...`), `CLIENT_HELLO` handshake bytes, command opcode numbers, and standard SIG Heart Rate / Battery / Device Information service integration notes.

## 3. WHOOP Healthspan Methodology
- **Reference:** WHOOP 2025 Healthspan White Paper (*Using All-Cause Mortality Risk to Calculate an Effective Age*)
- **Used for:** Public 9-metric epidemiological effective-age structure (WHOOP Age & 30-day Pace of Aging).

---
Disclaimer: This is an independent, local-first personal wellness project. It is not affiliated with, endorsed by, or certified by WHOOP, Inc., and is not a medical device.
