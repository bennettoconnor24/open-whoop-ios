import OpenWhoopCore
import SwiftUI

struct BloodPressureView: View {
    @EnvironmentObject var state: AppState
    @State private var showAddReading = false
    @State private var systolicInput: Int = 118
    @State private var diastolicInput: Int = 76

    private var insight: BloodPressureInsight { state.bloodPressureInsight }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    // Daily Estimate Card
                    VStack(alignment: .leading, spacing: 12) {
                        HStack {
                            Text("DAILY BLOOD PRESSURE INSIGHT")
                                .font(.caption.bold())
                                .foregroundStyle(.secondary)
                            Spacer()
                            Text(insight.category.rawValue.uppercased())
                                .font(.caption2.bold())
                                .padding(.horizontal, 8)
                                .padding(.vertical, 3)
                                .background(categoryColor.opacity(0.2))
                                .foregroundStyle(categoryColor)
                                .clipShape(Capsule())
                        }

                        if let sysRange = insight.systolicRange, let diaRange = insight.diastolicRange {
                            HStack(spacing: 24) {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("SYSTOLIC (mmHg)")
                                        .font(.caption2)
                                        .foregroundStyle(.secondary)
                                    Text("\(sysRange.lowerBound)–\(sysRange.upperBound)")
                                        .font(.system(size: 34, weight: .bold, design: .rounded))
                                }
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("DIASTOLIC (mmHg)")
                                        .font(.caption2)
                                        .foregroundStyle(.secondary)
                                    Text("\(diaRange.lowerBound)–\(diaRange.upperBound)")
                                        .font(.system(size: 34, weight: .bold, design: .rounded))
                                }
                            }
                        } else {
                            VStack(alignment: .leading, spacing: 6) {
                                Text("Calibration Required (\(insight.calibrationCount)/\(insight.requiredCalibrations))")
                                    .font(.title3.bold())
                                ProgressView(value: Double(insight.calibrationCount), total: Double(insight.requiredCalibrations))
                                    .tint(.cyan)
                            }
                        }

                        Text(insight.note)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    .padding()
                    .background(Color.white.opacity(0.06))
                    .clipShape(RoundedRectangle(cornerRadius: 16))

                    // Calibration Actions
                    HStack(spacing: 12) {
                        Button {
                            showAddReading = true
                        } label: {
                            Label("Log Cuff Reading", systemImage: "plus.circle.fill")
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(Color(red: 0.16, green: 0.87, blue: 0.56))

                        Button {
                            Task { await state.importHealthKitCuffReadings() }
                        } label: {
                            Label("Apple Health", systemImage: "heart.fill")
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.bordered)
                    }

                    // Disclaimer Banner
                    HStack(alignment: .top, spacing: 10) {
                        Image(systemName: "info.circle.fill")
                            .foregroundStyle(.yellow)
                        Text("Wellness Estimate Only: WHOOP 5.0 does not directly measure blood pressure. Daily ranges are estimated from your 3+ cuff calibrations and overnight RHR/HRV shifts. Always use a validated cuff for medical decisions.")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                    .padding()
                    .background(Color.yellow.opacity(0.08))
                    .clipShape(RoundedRectangle(cornerRadius: 12))

                    // Calibration History
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            Text("CUFF CALIBRATION HISTORY")
                                .font(.caption.bold())
                                .foregroundStyle(.secondary)
                            Spacer()
                            if !state.cuffReadings.isEmpty {
                                Button("Reset", role: .destructive) {
                                    state.resetCuffCalibrations()
                                }
                                .font(.caption)
                            }
                        }

                        if state.cuffReadings.isEmpty {
                            Text("No cuff readings logged yet. Take 3 resting measurements with a standard arm cuff to calibrate.")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .padding()
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .background(Color.white.opacity(0.04))
                                .clipShape(RoundedRectangle(cornerRadius: 12))
                        } else {
                            ForEach(state.cuffReadings.reversed()) { reading in
                                HStack {
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text("\(reading.systolic)/\(reading.diastolic) mmHg")
                                            .font(.headline.monospacedDigit())
                                        Text("\(reading.source) · \(reading.date.formatted(date: .abbreviated, time: .shortened))")
                                            .font(.caption2)
                                            .foregroundStyle(.secondary)
                                    }
                                    Spacer()
                                    if let hr = reading.heartRate {
                                        Text("\(hr) bpm")
                                            .font(.caption.monospacedDigit())
                                            .foregroundStyle(.secondary)
                                    }
                                }
                                .padding()
                                .background(Color.white.opacity(0.06))
                                .clipShape(RoundedRectangle(cornerRadius: 12))
                            }
                        }
                    }
                }
                .padding()
            }
            .background(Color(red: 0.06, green: 0.07, blue: 0.09))
            .navigationTitle("Blood Pressure")
            .sheet(isPresented: $showAddReading) {
                NavigationStack {
                    Form {
                        Section("Enter Arm Cuff Measurement") {
                            Stepper("Systolic: \(systolicInput) mmHg", value: $systolicInput, in: 80...210)
                            Stepper("Diastolic: \(diastolicInput) mmHg", value: $diastolicInput, in: 45...130)
                        }
                    }
                    .navigationTitle("Log Cuff Reading")
                    .toolbar {
                        ToolbarItem(placement: .cancellationAction) {
                            Button("Cancel") { showAddReading = false }
                        }
                        ToolbarItem(placement: .confirmationAction) {
                            Button("Save") {
                                state.addCuffReading(systolic: systolicInput, diastolic: diastolicInput, heartRate: nil)
                                showAddReading = false
                            }
                        }
                    }
                }
            }
        }
    }

    private var categoryColor: Color {
        switch insight.category {
        case .optimal: return Color(red: 0.16, green: 0.87, blue: 0.56)
        case .elevated: return .yellow
        case .stage1: return .orange
        case .stage2: return .red
        case .uncalibrated: return .cyan
        }
    }
}
