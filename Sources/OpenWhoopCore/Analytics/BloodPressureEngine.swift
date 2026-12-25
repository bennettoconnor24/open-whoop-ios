import Foundation

public struct CuffCalibrationReading: Identifiable, Codable, Equatable, Sendable {
    public let id: UUID
    public let date: Date
    public let systolic: Int
    public let diastolic: Int
    public let heartRate: Int?
    public let source: String

    public init(
        id: UUID = UUID(),
        date: Date = Date(),
        systolic: Int,
        diastolic: Int,
        heartRate: Int? = nil,
        source: String = "Blood Pressure Cuff"
    ) {
        self.id = id
        self.date = date
        self.systolic = systolic
        self.diastolic = diastolic
        self.heartRate = heartRate
        self.source = source
    }
}

public enum BloodPressureCategory: String, Codable, Equatable, Sendable {
    case optimal = "Optimal"
    case elevated = "Elevated"
    case stage1 = "Stage 1 High"
    case stage2 = "Stage 2 High"
    case uncalibrated = "Calibration Needed"
}

public struct BloodPressureInsight: Equatable, Sendable {
    public let isCalibrated: Bool
    public let calibrationCount: Int
    public let requiredCalibrations: Int
    public let systolicRange: ClosedRange<Int>?
    public let diastolicRange: ClosedRange<Int>?
    public let systolicMidpoint: Int?
    public let diastolicMidpoint: Int?
    public let category: BloodPressureCategory
    public let note: String

    public init(
        isCalibrated: Bool,
        calibrationCount: Int,
        requiredCalibrations: Int = 3,
        systolicRange: ClosedRange<Int>?,
        diastolicRange: ClosedRange<Int>?,
        systolicMidpoint: Int?,
        diastolicMidpoint: Int?,
        category: BloodPressureCategory,
        note: String
    ) {
        self.isCalibrated = isCalibrated
        self.calibrationCount = calibrationCount
        self.requiredCalibrations = requiredCalibrations
        self.systolicRange = systolicRange
        self.diastolicRange = diastolicRange
        self.systolicMidpoint = systolicMidpoint
        self.diastolicMidpoint = diastolicMidpoint
        self.category = category
        self.note = note
    }
}

/// Cuff-calibrated blood pressure wellness estimation engine.
/// Mirrors WHOOP Life's 3-reading cuff calibration workflow and estimates daily
/// systolic/diastolic ranges from resting autonomic shifts (RHR, HRV, sleep/stress).
/// Clearly labeled as a non-medical wellness estimate.
public enum BloodPressureEngine {
    public static let requiredCalibrationReadings = 3

    public static func estimateDailyInsight(
        calibrations: [CuffCalibrationReading],
        currentRHR: Double,
        baselineRHR: Double,
        currentHRV: Double,
        baselineHRV: Double,
        sleepHours: Double
    ) -> BloodPressureInsight {
        guard calibrations.count >= requiredCalibrationReadings else {
            let remaining = requiredCalibrationReadings - calibrations.count
            return BloodPressureInsight(
                isCalibrated: false,
                calibrationCount: calibrations.count,
                requiredCalibrations: requiredCalibrationReadings,
                systolicRange: nil,
                diastolicRange: nil,
                systolicMidpoint: nil,
                diastolicMidpoint: nil,
                category: .uncalibrated,
                note: "Log \(remaining) more cuff reading\(remaining == 1 ? "" : "s") to establish your personal baseline."
            )
        }

        let recent = Array(calibrations.suffix(6))
        let baseSys = Double(recent.reduce(0) { $0 + $1.systolic }) / Double(recent.count)
        let baseDia = Double(recent.reduce(0) { $0 + $1.diastolic }) / Double(recent.count)

        // Autonomic shift deltas (higher RHR, lower HRV, short sleep -> higher vascular tone).
        let rhrDelta = currentRHR - baselineRHR
        let hrvRatio = baselineHRV > 1 ? log(max(currentHRV, 1) / baselineHRV) : 0
        let sleepPenalty = sleepHours < 6.5 ? (6.5 - sleepHours) * 1.6 : 0.0

        let sysShift = clamp(rhrDelta * 0.65 - hrvRatio * 6.0 + sleepPenalty, min: -12, max: 16)
        let diaShift = clamp(rhrDelta * 0.40 - hrvRatio * 3.8 + sleepPenalty * 0.6, min: -8, max: 11)

        let estSys = Int((baseSys + sysShift).rounded())
        let estDia = Int((baseDia + diaShift).rounded())

        let sysRange = max(80, estSys - 4)...min(200, estSys + 4)
        let diaRange = max(50, estDia - 3)...min(130, estDia + 3)

        let category = classify(systolic: estSys, diastolic: estDia)
        let trendNote: String
        if sysShift >= 3 {
            trendNote = "Estimated slightly above your cuff baseline (elevated sympathetic load). Wellness estimate only—confirm with a cuff."
        } else if sysShift <= -3 {
            trendNote = "Estimated below your cuff baseline (strong overnight recovery). Wellness estimate only."
        } else {
            trendNote = "Tracking near your calibrated cuff baseline. Wellness estimate only—re-calibrate monthly with a cuff."
        }

        return BloodPressureInsight(
            isCalibrated: true,
            calibrationCount: calibrations.count,
            requiredCalibrations: requiredCalibrationReadings,
            systolicRange: sysRange,
            diastolicRange: diaRange,
            systolicMidpoint: estSys,
            diastolicMidpoint: estDia,
            category: category,
            note: trendNote
        )
    }

    public static func classify(systolic: Int, diastolic: Int) -> BloodPressureCategory {
        if systolic >= 140 || diastolic >= 90 { return .stage2 }
        if systolic >= 130 || diastolic >= 80 { return .stage1 }
        if systolic >= 120 && diastolic < 80 { return .elevated }
        return .optimal
    }

    private static func clamp(_ value: Double, min lower: Double, max upper: Double) -> Double {
        Swift.max(lower, Swift.min(upper, value))
    }
}
