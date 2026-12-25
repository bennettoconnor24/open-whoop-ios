import Foundation

/// WHOOP 5.0 V5 command frame builder.
/// Adapted from satayutata/geniemax-core (MIT License).
/// Format: aa 01 <len LE> 00 01 <crc16-modbus(hdr)> <payload [35, seq, cmd, data...] pad4> <crc32/ISO-HDLC>
public enum WhoopFrame {
    public static func crc16modbus(_ data: [UInt8]) -> UInt16 {
        var crc: UInt16 = 0xFFFF
        for byte in data {
            crc ^= UInt16(byte)
            for _ in 0..<8 {
                crc = (crc & 1) != 0 ? (crc >> 1) ^ 0xA001 : (crc >> 1)
            }
        }
        return crc & 0xFFFF
    }

    private static let crc32Table: [UInt32] = {
        var table = [UInt32](repeating: 0, count: 256)
        for n in 0..<256 {
            var c = UInt32(n)
            for _ in 0..<8 {
                c = (c & 1) != 0 ? (0xEDB8_8320 ^ (c >> 1)) : (c >> 1)
            }
            table[n] = c
        }
        return table
    }()

    public static func crc32(_ data: [UInt8]) -> UInt32 {
        var c: UInt32 = 0xFFFF_FFFF
        for byte in data {
            c = crc32Table[Int((c ^ UInt32(byte)) & 0xFF)] ^ (c >> 8)
        }
        return c ^ 0xFFFF_FFFF
    }

    public static func build(seq: UInt8, cmd: UInt8, data: [UInt8] = []) -> [UInt8] {
        var payload: [UInt8] = [35, seq, cmd] + data
        while payload.count % 4 != 0 {
            payload.append(0)
        }
        let trailerCRC = crc32(payload)
        var framedPayload = payload
        framedPayload.append(UInt8(trailerCRC & 0xFF))
        framedPayload.append(UInt8((trailerCRC >> 8) & 0xFF))
        framedPayload.append(UInt8((trailerCRC >> 16) & 0xFF))
        framedPayload.append(UInt8((trailerCRC >> 24) & 0xFF))

        let declaredLen = framedPayload.count
        var header: [UInt8] = [
            0xAA, 0x01,
            UInt8(declaredLen & 0xFF),
            UInt8((declaredLen >> 8) & 0xFF),
            0x00, 0x01,
        ]
        let headerCRC = crc16modbus(header)
        header.append(UInt8(headerCRC & 0xFF))
        header.append(UInt8((headerCRC >> 8) & 0xFF))
        return header + framedPayload
    }

    public static func build(seq: UInt8, command: WhoopGATT.Command, data: [UInt8] = []) -> [UInt8] {
        build(seq: seq, cmd: command.rawValue, data: data)
    }

    public static func hex(_ bytes: [UInt8]) -> String {
        bytes.map { String(format: "%02x", $0) }.joined()
    }

    public static func bytes(_ hex: String) -> [UInt8] {
        let cleaned = hex.replacingOccurrences(of: " ", with: "")
        var out: [UInt8] = []
        out.reserveCapacity(cleaned.count / 2)
        var idx = cleaned.startIndex
        while idx < cleaned.endIndex {
            guard let next = cleaned.index(idx, offsetBy: 2, limitedBy: cleaned.endIndex) else { break }
            out.append(UInt8(cleaned[idx..<next], radix: 16) ?? 0)
            idx = next
        }
        return out
    }
}
