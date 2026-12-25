import XCTest
@testable import OpenWhoopCore

final class OpenWhoopCoreTests: XCTestCase {
    func testClientHelloFrameMatchesPublishedVector() {
        let built = WhoopFrame.build(seq: 1, command: .getHello, data: [0x01])
        XCTAssertEqual(built, WhoopGATT.clientHelloFrame)
    }

    func testTokenGatedFirmwareDetection() {
        XCTAssertTrue(WhoopGATT.isTokenGatedFirmware("50.43.1.0"))
        XCTAssertTrue(WhoopGATT.isTokenGatedFirmware("50.43.2.0"))
        XCTAssertTrue(WhoopGATT.isTokenGatedFirmware("51.0.0.0"))
        XCTAssertFalse(WhoopGATT.isTokenGatedFirmware("50.42.9.0"))
        XCTAssertFalse(WhoopGATT.isTokenGatedFirmware("41.15.1.0"))
    }

    func testStandardHeartRateMeasurementDecodeWithRRIntervals() {
        // Flags: 0x16 = 8-bit HR, contact supported & detected, RR intervals present
        // HR: 62 bpm; RR1: 1024 (1000ms); RR2: 972 (~949.2ms)
        let packet: [UInt8] = [0x16, 62, 0x00, 0x04, 0xCC, 0x03]
        let sample = WhoopDecode.decodeStandardHeartRate(packet)
        XCTAssertNotNil(sample)
        XCTAssertEqual(sample?.bpm, 62)
        XCTAssertEqual(sample?.sensorContactDetected, true)
        XCTAssertEqual(sample?.rrIntervalsMs.count, 2)
        XCTAssertEqual(sample?.rrIntervalsMs[0] ?? 0, 1000.0, accuracy: 0.5)
        XCTAssertEqual(sample?.rrIntervalsMs[1] ?? 0, 949.2, accuracy: 0.5)
    }

    func testRMSSDAndRecoveryMath() {
        let rr = [900.0, 940.0, 910.0, 960.0, 920.0, 950.0]
        let rmssd = CorePhysiologyEngine.rmssd(rrIntervalsMs: rr)
        XCTAssertNotNil(rmssd)
        XCTAssertGreaterThan(rmssd ?? 0, 20.0)

        let greenRec = CorePhysiologyEngine.recovery(zHRV: 1.2, zRHR: -0.8, zResp: -0.2, zSleep: 0.6)
        XCTAssertGreaterThan(greenRec, 75.0)
        XCTAssertEqual(CorePhysiologyEngine.recoveryZone(greenRec), "Green")
    }

    func testHealthspanProducesAllNineMetricsAndPaceOfAging() {
        let snapshots = DemoDataGenerator.makeSnapshots(days: 180)
        let profile = UserProfile(age: 32, sex: .male, weightKg: 78, heightCm: 180, leanBodyMassPercent: 83)
        let result = HealthspanEngine.calculate(snapshots: snapshots, profile: profile)

        XCTAssertEqual(result.contributions.count, 9)
        XCTAssertEqual(result.windowDaysUsed, 180)
        XCTAssertGreaterThanOrEqual(result.paceOfAging, -1.0)
        XCTAssertLessThanOrEqual(result.paceOfAging, 3.0)
        XCTAssertLessThan(result.whoopAge, profile.age)
    }

    func testBloodPressureRequiresThreeCuffCalibrations() {
        let twoReadings = Array(DemoDataGenerator.makeSampleCuffReadings().prefix(2))
        let uncalibrated = BloodPressureEngine.estimateDailyInsight(
            calibrations: twoReadings,
            currentRHR: 54,
            baselineRHR: 54,
            currentHRV: 75,
            baselineHRV: 75,
            sleepHours: 7.5
        )
        XCTAssertFalse(uncalibrated.isCalibrated)
        XCTAssertEqual(uncalibrated.category, .uncalibrated)

        let threeReadings = DemoDataGenerator.makeSampleCuffReadings()
        let calibrated = BloodPressureEngine.estimateDailyInsight(
            calibrations: threeReadings,
            currentRHR: 54,
            baselineRHR: 54,
            currentHRV: 75,
            baselineHRV: 75,
            sleepHours: 7.5
        )
        XCTAssertTrue(calibrated.isCalibrated)
        XCTAssertNotNil(calibrated.systolicRange)
        XCTAssertNotNil(calibrated.diastolicRange)
        XCTAssertEqual(calibrated.category, .optimal)
    }

    func testFrenchieCoachGeneratesSleepAndWorkoutDebriefs() {
        let snapshots = DemoDataGenerator.makeSnapshots(days: 180)
        let profile = UserProfile(age: 32, sex: .male, weightKg: 78, heightCm: 180, leanBodyMassPercent: 83)
        let healthspan = HealthspanEngine.calculate(snapshots: snapshots, profile: profile)
        var today = snapshots.last!
        today.recoveryScore = 82
        today.sleepDurationHours = 8.0
        today.sleepPerformance = 94
        today.dayStrain = 16.0

        let briefing = FrenchieCoachEngine.makeBriefing(
            today: today,
            baselineHRV: 72,
            baselineRHR: 54,
            healthspan: healthspan
        )

        XCTAssertEqual(briefing.coachName, "Coach Tito")
        XCTAssertEqual(briefing.mood, .hyped)
        XCTAssertEqual(briefing.sleepDebrief.topic, .sleep)
        XCTAssertEqual(briefing.workoutDebrief.topic, .workout)
        XCTAssertFalse(briefing.sleepDebrief.body.isEmpty)
        XCTAssertFalse(briefing.workoutDebrief.body.isEmpty)

        // Low-recovery + short-sleep check triggers Nap Patrol mood
        today.recoveryScore = 24
        today.sleepDurationHours = 5.2
        today.sleepPerformance = 65
        let tired = FrenchieCoachEngine.makeBriefing(
            today: today,
            baselineHRV: 72,
            baselineRHR: 54,
            healthspan: healthspan
        )
        XCTAssertEqual(tired.mood, .napTime)
        XCTAssertEqual(tired.sleepDebrief.mood, .napTime)
    }
}
