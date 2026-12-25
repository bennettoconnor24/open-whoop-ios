import Foundation

/// Decoded WHOOP 5.0 V5 binary frame.
/// Adapted from satayutata/geniemax-core (MIT License).
public enum WhoopRecord: Equatable, Sendable {
    /// Realtime heart rate frame (pt40 / k2).
    case realtimeHR(hr: Int)
    /// 1Hz history record (pt47 / k18): skin temperature (°C), HR, respiratory rate, unix timestamp.
    case history1Hz(tempC: Double, hr: Int, respRate: Int, timestamp: UInt32)
    /// IMU frame (pt43 / k21): 3-axis accelerometer (g) and gyroscope count.
    case imu(sampleCount: Int, ax0: Double, ay0: Double, az0: Double, gyroCount: Int, gx0: Int)
    /// Optical PPG frame (k20, len 2132): 25 PPG samples at 25Hz.
    case opticalPPG(samples: [UInt32])
    /// Historical data range response (pt36).
    case dataRange(head: UInt32, watermark: UInt32)
    /// Unmapped / control frame preserved for diagnostics.
    case other(packetType: Int, domain: Int, payloadLength: Int)
}

/// Decoded Bluetooth SIG Heart Rate Measurement characteristic (0x2A37).
public struct StandardHeartRateSample: Equatable, Sendable {
    public let bpm: Int
    /// Beat-to-beat RR intervals in milliseconds (converted from 1/1024 s).
    public let rrIntervalsMs: [Double]
    public let sensorContactDetected: Bool?
    public let timestamp: Date

    public init(bpm: Int, rrIntervalsMs: [Double], sensorContactDetected: Bool? = nil, timestamp: Date = Date()) {
        self.bpm = bpm
        self.rrIntervalsMs = rrIntervalsMs
        self.sensorContactDetected = sensorContactDetected
        self.timestamp = timestamp
    }
}

public enum WhoopDecode {
    public static let accScale = 4096.0

    @inline(__always) private static func u8(_ f: [UInt8], _ off: Int) -> Int { Int(f[8 + off]) }
    @inline(__always) private static func u16le(_ f: [UInt8], _ off: Int) -> Int {
        let o = 8 + off
        return Int(f[o]) | (Int(f[o + 1]) << 8)
    }
    @inline(__always) private static func i16le(_ f: [UInt8], _ off: Int) -> Int {
        let v = u16le(f, off)
        return v >= 0x8000 ? v - 0x10000 : v
    }
    @inline(__always) private static func u32le(_ f: [UInt8], _ off: Int) -> UInt32 {
        let o = 8 + off
        return UInt32(f[o])
            | (UInt32(f[o + 1]) << 8)
            | (UInt32(f[o + 2]) << 16)
            | (UInt32(f[o + 3]) << 24)
    }

    /// Deterministic per-frame decoder for complete WHOOP 5.0 AA-01 frames.
    public static func decode(_ frame: [UInt8]) -> WhoopRecord? {
        guard frame.count >= 10 else { return nil }
        let len = frame.count - 8
        let pt = u8(frame, 0)
        let k = u8(frame, 1)

        if pt == 40 {
            guard len >= 9 else { return nil }
            return .realtimeHR(hr: u8(frame, 8))
        }
        if pt == 47 && k == 18 && len >= 67 {
            let temp = Double(i16le(frame, 65)) / 100.0
            return .history1Hz(
                tempC: temp,
                hr: u8(frame, 14),
                respRate: u8(frame, 35),
                timestamp: u32le(frame, 7)
            )
        }
        if pt == 43 && k == 21 && len >= 620 {
            let nc = min(100, u16le(frame, 14))
            var gc = 0
            var gx = 0
            if len >= 1236 {
                gc = min(100, u16le(frame, 622))
                gx = i16le(frame, 632)
            }
            return .imu(
                sampleCount: nc,
                ax0: Double(i16le(frame, 20)) / accScale,
                ay0: Double(i16le(frame, 220)) / accScale,
                az0: Double(i16le(frame, 420)) / accScale,
                gyroCount: gc,
                gx0: gx
            )
        }
        if (pt == 43 || pt == 47) && k == 20 && len == 2132 {
            let samples = (0..<25).map { u32le(frame, 239 + 4 * $0) }
            return .opticalPPG(samples: samples)
        }
        if pt == 36 && len >= 22 {
            return .dataRange(head: u32le(frame, 14), watermark: u32le(frame, 18))
        }
        return .other(packetType: pt, domain: k, payloadLength: len)
    }

    /// Peak and mean |accel| - 1g across all batched samples in a k21 IMU frame.
    public static func imuBatch(_ frame: [UInt8]) -> (peak: Double, mean: Double) {
        let len = frame.count - 8
        guard frame.count >= 10, u8(frame, 0) == 43, u8(frame, 1) == 21, len >= 620 else { return (0, 0) }
        let nc = min(100, u16le(frame, 14))
        guard nc >= 1 else { return (0, 0) }
        var peak = 0.0
        var sum = 0.0
        for i in 0..<nc {
            let ax = Double(i16le(frame, 20 + 2 * i)) / accScale
            let ay = Double(i16le(frame, 220 + 2 * i)) / accScale
            let az = Double(i16le(frame, 420 + 2 * i)) / accScale
            let mag = abs((ax * ax + ay * ay + az * az).squareRoot() - 1.0)
            if mag > peak { peak = mag }
            sum += mag
        }
        return (peak, sum / Double(nc))
    }

    /// Parses standard Bluetooth SIG Heart Rate Measurement (0x2A37) packets.
    /// Works unbonded on WHOOP 5.0 even when proprietary history is firmware-gated.
    public static func decodeStandardHeartRate(_ data: [UInt8], timestamp: Date = Date()) -> StandardHeartRateSample? {
        guard data.count >= 2 else { return nil }
        let flags = data[0]
        let is16BitHR = (flags & 0x01) != 0
        let contactSupported = (flags & 0x04) != 0
        let contactDetected: Bool? = contactSupported ? ((flags & 0x02) != 0) : nil
        let hasEnergyExpended = (flags & 0x08) != 0
        let hasRRIntervals = (flags & 0x10) != 0

        var offset = 1
        let bpm: Int
        if is16BitHR {
            guard data.count >= offset + 2 else { return nil }
            bpm = Int(data[offset]) | (Int(data[offset + 1]) << 8)
            offset += 2
        } else {
            bpm = Int(data[offset])
            offset += 1
        }

        if hasEnergyExpended {
            offset += 2
        }

        var rrMs: [Double] = []
        if hasRRIntervals {
            while offset + 1 < data.count {
                let raw = UInt16(data[offset]) | (UInt16(data[offset + 1]) << 8)
                // SIG 0x2A37 resolution is 1/1024 seconds.
                let ms = (Double(raw) / 1024.0) * 1000.0
                if ms >= 250 && ms <= 2200 {
                    rrMs.append(ms)
                }
                offset += 2
            }
        }

        return StandardHeartRateSample(
            bpm: bpm,
            rrIntervalsMs: rrMs,
            sensorContactDetected: contactDetected,
            timestamp: timestamp
        )
    }
}

/// Streaming reassembler for fragmented WHOOP 5.0 BLE notification chunks.
public final class WhoopFrameAccum {
    private static let maxFrameLength = 8192
    private var buffer: [UInt8] = []

    public init() {}

    public func reset() {
        buffer.removeAll()
    }

    public func feed(_ chunk: [UInt8]) -> [[UInt8]] {
        buffer.append(contentsOf: chunk)
        var frames: [[UInt8]] = []
        while true {
            guard let start = buffer.firstIndex(of: 0xAA) else {
                buffer.removeAll()
                break
            }
            if start > 0 {
                buffer.removeFirst(start)
            }
            if buffer.count < 8 { break }
            if buffer[1] != 0x01 {
                buffer.removeFirst()
                continue
            }
            let declared = Int(buffer[2]) | (Int(buffer[3]) << 8)
            let frameLength = declared + 8
            if frameLength > Self.maxFrameLength || frameLength < 12 {
                buffer.removeFirst()
                continue
            }
            if buffer.count < frameLength { break }
            frames.append(Array(buffer[0..<frameLength]))
            buffer.removeFirst(frameLength)
        }
        return frames
    }
}
