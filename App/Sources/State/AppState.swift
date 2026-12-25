import Combine
import Foundation
import OpenWhoopCore
import SwiftUI

@MainActor
public final class AppState: ObservableObject {
    @Published public var ble = WhoopBLEManager()
    @Published public var healthKit = HealthKitManager()

    @Published public var profile: UserProfile {
        didSet { persistProfile() }
    }
    @Published public var snapshots: [DailyHealthSnapshot]
    @Published public var cuffReadings: [CuffCalibrationReading] {
        didSet { persistCuffReadings() }
    }
    @Published public var demoModeEnabled: Bool = true {
        didSet {
            if demoModeEnabled {
                snapshots = DemoDataGenerator.makeSnapshots(days: 180)
                if cuffReadings.isEmpty {
                    cuffReadings = DemoDataGenerator.makeSampleCuffReadings()
                }
            }
        }
    }

    @Published public var liveRMSSD: Double?

    private var cancellables = Set<AnyCancellable>()
    private let profileKey = "openwhoop.profile.v1"
    private let cuffKey = "openwhoop.cuff.v1"

    public init() {
        if let data = UserDefaults.standard.data(forKey: "openwhoop.profile.v1"),
           let saved = try? JSONDecoder().decode(UserProfile.self, from: data) {
            self.profile = saved
        } else {
            self.profile = UserProfile()
        }

        if let data = UserDefaults.standard.data(forKey: "openwhoop.cuff.v1"),
           let saved = try? JSONDecoder().decode([CuffCalibrationReading].self, from: data) {
            self.cuffReadings = saved
        } else {
            self.cuffReadings = DemoDataGenerator.makeSampleCuffReadings()
        }

        self.snapshots = DemoDataGenerator.makeSnapshots(days: 180)
        bindBLECallbacks()
        forwardChildChanges()
    }

    /// SwiftUI does not observe nested ObservableObjects, so republish their changes.
    private func forwardChildChanges() {
        ble.objectWillChange
            .sink { [weak self] _ in self?.objectWillChange.send() }
            .store(in: &cancellables)
        healthKit.objectWillChange
            .sink { [weak self] _ in self?.objectWillChange.send() }
            .store(in: &cancellables)
    }

    private func bindBLECallbacks() {
        ble.onHeartRateSample = { [weak self] sample in
            guard let self else { return }
            if let rmssd = CorePhysiologyEngine.rmssd(rrIntervalsMs: self.ble.latestRRIntervalsMs) {
                self.liveRMSSD = rmssd
            }
            if !self.snapshots.isEmpty, sample.bpm > 30 {
                let idx = self.snapshots.count - 1
                if let rmssd = self.liveRMSSD {
                    self.snapshots[idx].hrvMs = rmssd.rounded()
                }
            }
        }

        ble.onWhoopRecord = { [weak self] record in
            guard let self, !self.snapshots.isEmpty else { return }
            let idx = self.snapshots.count - 1
            switch record {
            case .history1Hz(let tempC, _, let resp, _):
                if resp > 6 && resp < 35 {
                    self.snapshots[idx].respiratoryRate = Double(resp)
                }
                if tempC > 28 && tempC < 42 {
                    self.snapshots[idx].skinTempDeltaC = ((tempC - 33.8) * 10).rounded() / 10
                }
            default:
                break
            }
        }
    }

    public var today: DailyHealthSnapshot {
        snapshots.last ?? DemoDataGenerator.makeSnapshots(days: 1)[0]
    }

    public var baselineRHR: Double {
        let recent = snapshots.suffix(30)
        guard !recent.isEmpty else { return today.restingHeartRate }
        return recent.reduce(0.0) { $0 + $1.restingHeartRate } / Double(recent.count)
    }

    public var baselineHRV: Double {
        let recent = snapshots.suffix(30)
        guard !recent.isEmpty else { return today.hrvMs }
        return recent.reduce(0.0) { $0 + $1.hrvMs } / Double(recent.count)
    }

    public var healthspan: HealthspanResult {
        HealthspanEngine.calculate(snapshots: snapshots, profile: profile)
    }

    public var bloodPressureInsight: BloodPressureInsight {
        BloodPressureEngine.estimateDailyInsight(
            calibrations: cuffReadings,
            currentRHR: today.restingHeartRate,
            baselineRHR: baselineRHR,
            currentHRV: liveRMSSD ?? today.hrvMs,
            baselineHRV: baselineHRV,
            sleepHours: today.sleepDurationHours
        )
    }

    public var coachBriefing: FrenchieBriefing {
        FrenchieCoachEngine.makeBriefing(
            today: today,
            baselineHRV: baselineHRV,
            baselineRHR: baselineRHR,
            healthspan: healthspan
        )
    }

    public func addCuffReading(systolic: Int, diastolic: Int, heartRate: Int?) {
        let reading = CuffCalibrationReading(
            date: Date(),
            systolic: systolic,
            diastolic: diastolic,
            heartRate: heartRate ?? ble.liveHeartRate
        )
        cuffReadings.append(reading)
        Task {
            await healthKit.saveBloodPressureReading(reading)
        }
    }

    public func importHealthKitCuffReadings() async {
        if !healthKit.isAuthorized {
            await healthKit.requestAuthorization()
        }
        let imported = await healthKit.fetchRecentBloodPressureReadings(limit: 10)
        guard !imported.isEmpty else { return }
        for item in imported {
            if !cuffReadings.contains(where: { abs($0.date.timeIntervalSince(item.date)) < 60 }) {
                cuffReadings.append(item)
            }
        }
        cuffReadings.sort { $0.date < $1.date }
    }

    public func resetCuffCalibrations() {
        cuffReadings.removeAll()
    }

    private func persistProfile() {
        if let data = try? JSONEncoder().encode(profile) {
            UserDefaults.standard.set(data, forKey: profileKey)
        }
    }

    private func persistCuffReadings() {
        if let data = try? JSONEncoder().encode(cuffReadings) {
            UserDefaults.standard.set(data, forKey: cuffKey)
        }
    }
}
