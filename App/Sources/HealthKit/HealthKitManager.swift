import Foundation
import HealthKit
import OpenWhoopCore

/// Local Apple HealthKit bridge for importing/exporting blood pressure cuff readings
/// and biometric metrics (HR, HRV, RHR, Sleep).
@MainActor
public final class HealthKitManager: ObservableObject {
    @Published public var isAuthorized: Bool = false
    @Published public var statusMessage: String = "Not connected"

    private let store = HKHealthStore()

    public init() {}

    public var isAvailable: Bool {
        HKHealthStore.isHealthDataAvailable()
    }

    public func requestAuthorization() async {
        guard isAvailable else {
            statusMessage = "HealthKit unavailable on this device"
            return
        }
        guard
            let sysType = HKObjectType.quantityType(forIdentifier: .bloodPressureSystolic),
            let diaType = HKObjectType.quantityType(forIdentifier: .bloodPressureDiastolic),
            let hrType = HKObjectType.quantityType(forIdentifier: .heartRate),
            let hrvType = HKObjectType.quantityType(forIdentifier: .heartRateVariabilitySDNN),
            let rhrType = HKObjectType.quantityType(forIdentifier: .restingHeartRate)
        else { return }

        let readTypes: Set<HKObjectType> = [sysType, diaType, hrType, hrvType, rhrType]
        let shareTypes: Set<HKSampleType> = [sysType, diaType, hrType]

        do {
            try await store.requestAuthorization(toShare: shareTypes, read: readTypes)
            isAuthorized = true
            statusMessage = "Connected to Apple Health"
        } catch {
            statusMessage = "HealthKit error: \(error.localizedDescription)"
        }
    }

    /// Imports recent blood pressure cuff correlations stored in Apple Health.
    public func fetchRecentBloodPressureReadings(limit: Int = 10) async -> [CuffCalibrationReading] {
        guard
            isAvailable,
            let corrType = HKObjectType.correlationType(forIdentifier: .bloodPressure),
            let sysType = HKQuantityType.quantityType(forIdentifier: .bloodPressureSystolic),
            let diaType = HKQuantityType.quantityType(forIdentifier: .bloodPressureDiastolic)
        else { return [] }

        let sort = NSSortDescriptor(key: HKSampleSortIdentifierEndDate, ascending: false)
        return await withCheckedContinuation { continuation in
            let query = HKSampleQuery(
                sampleType: corrType,
                predicate: nil,
                limit: limit,
                sortDescriptors: [sort]
            ) { _, samples, _ in
                let correlations = (samples as? [HKCorrelation]) ?? []
                let readings: [CuffCalibrationReading] = correlations.compactMap { corr in
                    guard
                        let sysSample = corr.objects(for: sysType).first as? HKQuantitySample,
                        let diaSample = corr.objects(for: diaType).first as? HKQuantitySample
                    else { return nil }
                    let sys = Int(sysSample.quantity.doubleValue(for: .millimeterOfMercury()).rounded())
                    let dia = Int(diaSample.quantity.doubleValue(for: .millimeterOfMercury()).rounded())
                    return CuffCalibrationReading(
                        date: corr.endDate,
                        systolic: sys,
                        diastolic: dia,
                        source: "Apple Health Cuff"
                    )
                }
                continuation.resume(returning: readings.reversed())
            }
            store.execute(query)
        }
    }

    /// Saves a manual cuff blood pressure reading to Apple Health.
    public func saveBloodPressureReading(_ reading: CuffCalibrationReading) async {
        guard
            isAvailable,
            isAuthorized,
            let corrType = HKObjectType.correlationType(forIdentifier: .bloodPressure),
            let sysType = HKQuantityType.quantityType(forIdentifier: .bloodPressureSystolic),
            let diaType = HKQuantityType.quantityType(forIdentifier: .bloodPressureDiastolic)
        else { return }

        let sysQty = HKQuantity(unit: .millimeterOfMercury(), doubleValue: Double(reading.systolic))
        let diaQty = HKQuantity(unit: .millimeterOfMercury(), doubleValue: Double(reading.diastolic))
        let sysSample = HKQuantitySample(type: sysType, quantity: sysQty, start: reading.date, end: reading.date)
        let diaSample = HKQuantitySample(type: diaType, quantity: diaQty, start: reading.date, end: reading.date)
        let correlation = HKCorrelation(type: corrType, start: reading.date, end: reading.date, objects: [sysSample, diaSample])

        try? await store.save(correlation)
    }
}
