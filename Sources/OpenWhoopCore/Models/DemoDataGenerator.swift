import Foundation

/// Generates a deterministic 180-day sample dataset so every view
/// (Today, 6-month Healthspan / WHOOP Age, Blood Pressure Insights, Sleep & Strain)
/// can be explored immediately before pairing a physical WHOOP 5.0 strap.
public enum DemoDataGenerator {
    public static func makeSnapshots(days: Int = 180, endingOn endDate: Date = Date()) -> [DailyHealthSnapshot] {
        let calendar = Calendar.current
        var out: [DailyHealthSnapshot] = []
        out.reserveCapacity(days)

        for offset in stride(from: days - 1, through: 0, by: -1) {
            let date = calendar.date(byAdding: .day, value: -offset, to: endDate) ?? endDate
            let i = Double(days - 1 - offset)
            let wave = sin(i * 0.45)
            let recentBoost = offset < 30 ? 1.0 : 0.0

            let sleepHours = 7.45 + 0.45 * sin(i * 0.6) + 0.15 * recentBoost
            let rem = sleepHours * 0.23
            let deep = sleepHours * 0.20
            let light = max(0, sleepHours - rem - deep)
            let awake = 0.45

            let rhr = 53.5 - 1.2 * recentBoost + 1.8 * cos(i * 0.35)
            let hrv = 74.0 + 6.0 * recentBoost + 11.0 * wave
            let recovery = min(98, max(28, 72.0 + 16.0 * wave + 4.0 * recentBoost))
            let strain = min(19.5, max(5.0, 12.6 + 3.8 * sin(i * 0.9)))
            let isStrengthDay = Int(i) % 3 == 0

            out.append(
                DailyHealthSnapshot(
                    date: date,
                    recoveryScore: recovery.rounded(),
                    sleepPerformance: min(100, (sleepHours / 7.8) * 100).rounded(),
                    sleepDurationHours: (sleepHours * 10).rounded() / 10,
                    sleepConsistencyPercent: min(96, max(72, 84.0 + 5.0 * sin(i * 0.25) + 2.0 * recentBoost)).rounded(),
                    sleepStages: SleepStageBreakdown(
                        awakeHours: awake,
                        lightHours: (light * 10).rounded() / 10,
                        remHours: (rem * 10).rounded() / 10,
                        deepHours: (deep * 10).rounded() / 10
                    ),
                    dayStrain: (strain * 10).rounded() / 10,
                    hrvMs: hrv.rounded(),
                    restingHeartRate: rhr.rounded(),
                    respiratoryRate: ((14.3 + 0.4 * sin(i * 0.5)) * 10).rounded() / 10,
                    skinTempDeltaC: ((0.1 * sin(i * 0.7)) * 10).rounded() / 10,
                    spo2Percent: (97.6 + 0.6 * cos(i * 0.3)).rounded(),
                    dailySteps: Int(8600 + 2100 * abs(sin(i * 0.8)) + 700 * recentBoost),
                    zone1To3Minutes: 28.0 + 14.0 * abs(sin(i * 0.65)),
                    zone4To5Minutes: Int(i) % 2 == 0 ? 11.0 : 3.0,
                    strengthMinutes: isStrengthDay ? 35.0 : 0.0,
                    vo2Max: 48.5 + 1.2 * recentBoost,
                    activeCalories: 640 + 240 * abs(sin(i * 0.9))
                )
            )
        }
        return out
    }

    public static func makeSampleCuffReadings(endingOn endDate: Date = Date()) -> [CuffCalibrationReading] {
        let cal = Calendar.current
        return [
            CuffCalibrationReading(
                date: cal.date(byAdding: .day, value: -10, to: endDate) ?? endDate,
                systolic: 118,
                diastolic: 76,
                heartRate: 54
            ),
            CuffCalibrationReading(
                date: cal.date(byAdding: .day, value: -5, to: endDate) ?? endDate,
                systolic: 116,
                diastolic: 74,
                heartRate: 53
            ),
            CuffCalibrationReading(
                date: cal.date(byAdding: .day, value: -1, to: endDate) ?? endDate,
                systolic: 119,
                diastolic: 75,
                heartRate: 55
            ),
        ]
    }
}
