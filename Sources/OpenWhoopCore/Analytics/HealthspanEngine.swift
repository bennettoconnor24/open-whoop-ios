import Foundation

public struct HealthspanMetricContribution: Identifiable, Equatable, Sendable {
    public let id: String
    public let title: String
    public let category: String
    public let currentValueFormatted: String
    public let targetFormatted: String
    /// Negative = subtracts years (younger); Positive = adds years (older).
    public let ageImpactYears: Double
    /// 0...1 progress toward longevity target.
    public let progress: Double

    public init(
        id: String,
        title: String,
        category: String,
        currentValueFormatted: String,
        targetFormatted: String,
        ageImpactYears: Double,
        progress: Double
    ) {
        self.id = id
        self.title = title
        self.category = category
        self.currentValueFormatted = currentValueFormatted
        self.targetFormatted = targetFormatted
        self.ageImpactYears = ageImpactYears
        self.progress = progress
    }
}

public struct HealthspanResult: Equatable, Sendable {
    public let chronologicalAge: Double
    public let whoopAge: Double
    /// Negative means younger than chronological age.
    public let ageDeltaYears: Double
    /// Rate of aging multiplier from -1.0x (reversing) to 3.0x (accelerated). 1.0x = steady.
    public let paceOfAging: Double
    public let paceLabel: String
    public let contributions: [HealthspanMetricContribution]
    public let windowDaysUsed: Int

    public init(
        chronologicalAge: Double,
        whoopAge: Double,
        ageDeltaYears: Double,
        paceOfAging: Double,
        paceLabel: String,
        contributions: [HealthspanMetricContribution],
        windowDaysUsed: Int
    ) {
        self.chronologicalAge = chronologicalAge
        self.whoopAge = whoopAge
        self.ageDeltaYears = ageDeltaYears
        self.paceOfAging = paceOfAging
        self.paceLabel = paceLabel
        self.contributions = contributions
        self.windowDaysUsed = windowDaysUsed
    }
}

/// Implements the 9-metric Healthspan (WHOOP Age & Pace of Aging) model
/// based on the published WHOOP 2025 Healthspan White Paper methodology:
/// effective age derived from all-cause mortality risk profiles with collinearity damping.
public enum HealthspanEngine {
    /// Calculates 6-month WHOOP Age and 30-day Pace of Aging from daily health snapshots.
    public static func calculate(
        snapshots: [DailyHealthSnapshot],
        profile: UserProfile
    ) -> HealthspanResult {
        let sorted = snapshots.sorted { $0.date < $1.date }
        let longWindow = Array(sorted.suffix(180))
        let shortWindow = Array(sorted.suffix(30))

        let longEval = evaluateWindow(longWindow, profile: profile)
        let shortEval = evaluateWindow(shortWindow.isEmpty ? longWindow : shortWindow, profile: profile)

        let whoopAge = clamp(profile.age + longEval.totalDeltaYears, min: 18, max: 95)
        let projectedShortAge = clamp(profile.age + shortEval.totalDeltaYears, min: 18, max: 95)

        // Pace of Aging compares 30-day trajectory against 6-month baseline (1.0x = steady).
        // If 30-day projected age is younger than current WHOOP Age, pace slows (< 1.0x).
        let trajectoryDelta = projectedShortAge - whoopAge
        let pace = clamp(1.0 + trajectoryDelta * 0.45, min: -1.0, max: 3.0)
        let paceLabel: String
        if pace < 0.0 {
            paceLabel = "Reversing"
        } else if pace < 0.85 {
            paceLabel = "Slowing"
        } else if pace <= 1.15 {
            paceLabel = "Steady"
        } else {
            paceLabel = "Accelerated"
        }

        return HealthspanResult(
            chronologicalAge: profile.age,
            whoopAge: (whoopAge * 10).rounded() / 10,
            ageDeltaYears: ((whoopAge - profile.age) * 10).rounded() / 10,
            paceOfAging: (pace * 10).rounded() / 10,
            paceLabel: paceLabel,
            contributions: longEval.contributions,
            windowDaysUsed: longWindow.count
        )
    }

    private static func evaluateWindow(
        _ window: [DailyHealthSnapshot],
        profile: UserProfile
    ) -> (totalDeltaYears: Double, contributions: [HealthspanMetricContribution]) {
        guard !window.isEmpty else {
            return (0, [])
        }
        let n = Double(window.count)

        let avgSleepHrs = window.reduce(0.0) { $0 + $1.sleepDurationHours } / n
        let avgSleepConsistency = window.reduce(0.0) { $0 + $1.sleepConsistencyPercent } / n
        let weeklyZ1to3 = (window.reduce(0.0) { $0 + $1.zone1To3Minutes } / n) * 7.0
        let weeklyZ4to5 = (window.reduce(0.0) { $0 + $1.zone4To5Minutes } / n) * 7.0
        let weeklyStrength = (window.reduce(0.0) { $0 + $1.strengthMinutes } / n) * 7.0
        let avgSteps = window.reduce(0.0) { $0 + Double($1.dailySteps) } / n
        let avgVO2 = window.reduce(0.0) { $0 + $1.vo2Max } / n
        let avgRHR = window.reduce(0.0) { $0 + $1.restingHeartRate } / n
        let lbmPct = profile.leanBodyMassPercent

        // 1. Sleep Consistency (Target: 85%+)
        let sleepConsImpact = clamp((75.0 - avgSleepConsistency) * 0.08, min: -1.8, max: 2.5)

        // 2. Sleep Duration (Target: 7.5h; U-shaped mortality curve)
        let sleepDurImpact: Double
        if avgSleepHrs >= 7.0 && avgSleepHrs <= 8.5 {
            sleepDurImpact = -0.8 - (1.0 - abs(avgSleepHrs - 7.75) / 0.75) * 0.4
        } else if avgSleepHrs < 7.0 {
            sleepDurImpact = clamp((7.0 - avgSleepHrs) * 1.4, min: 0.0, max: 3.0)
        } else {
            sleepDurImpact = clamp((avgSleepHrs - 8.5) * 0.8, min: 0.0, max: 1.5)
        }

        // 3. HR Zones 1-3 (Target: 150-300 min/week aerobic base)
        let z13Impact = clamp((150.0 - weeklyZ1to3) / 100.0 * 1.1, min: -2.0, max: 2.2)

        // 4. HR Zones 4-5 (Target: 30-75 min/week vigorous cardio)
        let z45Impact = clamp((30.0 - weeklyZ4to5) / 25.0 * 1.2, min: -2.2, max: 1.8)

        // 5. Strength Activity (Target: 60+ min/week)
        let strengthImpact = clamp((60.0 - weeklyStrength) / 45.0 * 1.1, min: -1.8, max: 1.8)

        // 6. Daily Steps (Target: 8,000-10,000+ steps/day)
        let stepsImpact = clamp((7500.0 - avgSteps) / 2500.0 * 0.9, min: -1.8, max: 2.2)

        // 7. VO2 Max (Sex- & age-adjusted reference curve; strongest longevity predictor)
        let refVO2 = (profile.sex == .male ? 42.0 : 36.0) - max(0, profile.age - 25.0) * 0.28
        let vo2Impact = clamp((refVO2 - avgVO2) * 0.22, min: -3.5, max: 4.0)

        // 8. Resting Heart Rate (Target: <= 55 bpm)
        let rhrImpact = clamp((avgRHR - 60.0) * 0.12, min: -1.8, max: 2.5)

        // 9. Lean Body Mass % (Target: >= 80% male, >= 73% female)
        let refLBM = profile.sex == .male ? 80.0 : 73.0
        let lbmImpact = clamp((refLBM - lbmPct) * 0.15, min: -1.5, max: 2.0)

        // Collinearity damping (0.82) to avoid double-counting overlapping cardio/sleep signals,
        // matching WHOOP's overlap correction described in the Healthspan White Paper.
        let damping = 0.82
        let rawContributions: [(String, String, String, String, String, Double, Double)] = [
            ("vo2", "VO₂ Max", "Fitness", String(format: "%.1f mL/kg", avgVO2), String(format: "%.0f+", refVO2 + 4), vo2Impact * damping, clamp(avgVO2 / (refVO2 + 8), min: 0, max: 1)),
            ("rhr", "Resting Heart Rate", "Fitness", String(format: "%.0f bpm", avgRHR), "≤ 55 bpm", rhrImpact * damping, clamp((80.0 - avgRHR) / 30.0, min: 0, max: 1)),
            ("sleep_dur", "Sleep Duration", "Sleep", String(format: "%.1f hrs", avgSleepHrs), "7.5–8.0 hrs", sleepDurImpact * damping, clamp(avgSleepHrs / 8.0, min: 0, max: 1)),
            ("sleep_con", "Sleep Consistency", "Sleep", String(format: "%.0f%%", avgSleepConsistency), "85%+", sleepConsImpact * damping, clamp(avgSleepConsistency / 90.0, min: 0, max: 1)),
            ("z13", "HR Zones 1–3", "Activity", String(format: "%.0f min/wk", weeklyZ1to3), "180+ min/wk", z13Impact * damping, clamp(weeklyZ1to3 / 240.0, min: 0, max: 1)),
            ("z45", "HR Zones 4–5", "Activity", String(format: "%.0f min/wk", weeklyZ4to5), "45+ min/wk", z45Impact * damping, clamp(weeklyZ4to5 / 60.0, min: 0, max: 1)),
            ("strength", "Strength Training", "Activity", String(format: "%.0f min/wk", weeklyStrength), "60+ min/wk", strengthImpact * damping, clamp(weeklyStrength / 90.0, min: 0, max: 1)),
            ("steps", "Daily Steps", "Activity", "\(Int(avgSteps.rounded()))", "8,000+", stepsImpact * damping, clamp(avgSteps / 10000.0, min: 0, max: 1)),
            ("lbm", "Lean Body Mass", "Body", String(format: "%.1f%%", lbmPct), String(format: "%.0f%%+", refLBM), lbmImpact * damping, clamp(lbmPct / (refLBM + 5), min: 0, max: 1)),
        ]

        let contributions = rawContributions.map { item in
            HealthspanMetricContribution(
                id: item.0,
                title: item.1,
                category: item.2,
                currentValueFormatted: item.3,
                targetFormatted: item.4,
                ageImpactYears: (item.5 * 10).rounded() / 10,
                progress: item.6
            )
        }
        let totalDelta = contributions.reduce(0.0) { $0 + $1.ageImpactYears }
        return (totalDelta, contributions)
    }

    private static func clamp(_ value: Double, min lower: Double, max upper: Double) -> Double {
        Swift.max(lower, Swift.min(upper, value))
    }
}
