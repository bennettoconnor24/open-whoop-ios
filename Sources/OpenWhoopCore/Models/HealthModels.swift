import Foundation

public enum BiologicalSex: String, Codable, CaseIterable, Sendable {
    case male = "Male"
    case female = "Female"
}

public struct UserProfile: Codable, Equatable, Sendable {
    public var age: Double
    public var sex: BiologicalSex
    public var weightKg: Double
    public var heightCm: Double
    public var leanBodyMassPercent: Double
    public var maxHeartRateOverride: Double?

    public init(
        age: Double = 30,
        sex: BiologicalSex = .male,
        weightKg: Double = 78,
        heightCm: Double = 180,
        leanBodyMassPercent: Double = 82,
        maxHeartRateOverride: Double? = nil
    ) {
        self.age = age
        self.sex = sex
        self.weightKg = weightKg
        self.heightCm = heightCm
        self.leanBodyMassPercent = leanBodyMassPercent
        self.maxHeartRateOverride = maxHeartRateOverride
    }

    public var effectiveHRMax: Double {
        maxHeartRateOverride ?? CorePhysiologyEngine.tanakaHRMax(age: age)
    }
}

public struct SleepStageBreakdown: Codable, Equatable, Sendable {
    public var awakeHours: Double
    public var lightHours: Double
    public var remHours: Double
    public var deepHours: Double

    public init(awakeHours: Double, lightHours: Double, remHours: Double, deepHours: Double) {
        self.awakeHours = awakeHours
        self.lightHours = lightHours
        self.remHours = remHours
        self.deepHours = deepHours
    }

    public var totalSleepHours: Double {
        lightHours + remHours + deepHours
    }

    public var restorativeHours: Double {
        remHours + deepHours
    }
}

public struct DailyHealthSnapshot: Identifiable, Codable, Equatable, Sendable {
    public let id: UUID
    public let date: Date
    public var recoveryScore: Double          // 0...100
    public var sleepPerformance: Double       // 0...100
    public var sleepDurationHours: Double
    public var sleepConsistencyPercent: Double // 0...100
    public var sleepStages: SleepStageBreakdown
    public var dayStrain: Double              // 0...21
    public var hrvMs: Double                  // RMSSD in ms
    public var restingHeartRate: Double       // bpm
    public var respiratoryRate: Double        // breaths/min
    public var skinTempDeltaC: Double         // °C vs personal baseline
    public var spo2Percent: Double            // 90...100
    public var dailySteps: Int
    public var zone1To3Minutes: Double
    public var zone4To5Minutes: Double
    public var strengthMinutes: Double
    public var vo2Max: Double
    public var activeCalories: Double

    public init(
        id: UUID = UUID(),
        date: Date,
        recoveryScore: Double,
        sleepPerformance: Double,
        sleepDurationHours: Double,
        sleepConsistencyPercent: Double,
        sleepStages: SleepStageBreakdown,
        dayStrain: Double,
        hrvMs: Double,
        restingHeartRate: Double,
        respiratoryRate: Double,
        skinTempDeltaC: Double,
        spo2Percent: Double,
        dailySteps: Int,
        zone1To3Minutes: Double,
        zone4To5Minutes: Double,
        strengthMinutes: Double,
        vo2Max: Double,
        activeCalories: Double
    ) {
        self.id = id
        self.date = date
        self.recoveryScore = recoveryScore
        self.sleepPerformance = sleepPerformance
        self.sleepDurationHours = sleepDurationHours
        self.sleepConsistencyPercent = sleepConsistencyPercent
        self.sleepStages = sleepStages
        self.dayStrain = dayStrain
        self.hrvMs = hrvMs
        self.restingHeartRate = restingHeartRate
        self.respiratoryRate = respiratoryRate
        self.skinTempDeltaC = skinTempDeltaC
        self.spo2Percent = spo2Percent
        self.dailySteps = dailySteps
        self.zone1To3Minutes = zone1To3Minutes
        self.zone4To5Minutes = zone4To5Minutes
        self.strengthMinutes = strengthMinutes
        self.vo2Max = vo2Max
        self.activeCalories = activeCalories
    }
}
