import OpenWhoopCore
import SwiftUI

struct TodayView: View {
    @EnvironmentObject var state: AppState
    @State private var showCoachTito = false

    private var recoveryColor: Color {
        let score = state.today.recoveryScore
        if score >= 67 { return Color(red: 0.16, green: 0.87, blue: 0.56) }
        if score >= 34 { return Color.yellow }
        return Color.red
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    statusBanner

                    // Core Three Rings (Sleep / Recovery / Strain)
                    HStack(spacing: 14) {
                        MetricRingCard(
                            title: "SLEEP",
                            valueText: "\(Int(state.today.sleepPerformance))%",
                            progress: state.today.sleepPerformance / 100.0,
                            color: Color(red: 0.48, green: 0.65, blue: 1.0)
                        )
                        MetricRingCard(
                            title: "RECOVERY",
                            valueText: "\(Int(state.today.recoveryScore))%",
                            progress: state.today.recoveryScore / 100.0,
                            color: recoveryColor
                        )
                        MetricRingCard(
                            title: "STRAIN",
                            valueText: String(format: "%.1f", state.today.dayStrain),
                            progress: state.today.dayStrain / 21.0,
                            color: Color(red: 0.0, green: 0.72, blue: 0.98)
                        )
                    }

                    // Coach Tito — French Bulldog Trainer Card
                    coachTitoPreviewCard

                    // Live BLE Heart Rate & HRV Hero
                    liveBiometricsCard

                    // Healthspan + Blood Pressure Quick Strip
                    HStack(spacing: 12) {
                        quickHighlightCard(
                            title: "WHOOP AGE",
                            value: String(format: "%.1f", state.healthspan.whoopAge),
                            subtitle: String(format: "%+.1f yrs · %@", state.healthspan.ageDeltaYears, state.healthspan.paceLabel),
                            accent: state.healthspan.ageDeltaYears <= 0 ? .green : .orange
                        )
                        quickHighlightCard(
                            title: "BP ESTIMATE",
                            value: bpHeadlineText,
                            subtitle: state.bloodPressureInsight.category.rawValue,
                            accent: state.bloodPressureInsight.category == .optimal ? .green : .yellow
                        )
                    }

                    // Health Monitor Vitals Grid
                    VStack(alignment: .leading, spacing: 10) {
                        Text("HEALTH MONITOR")
                            .font(.caption.bold())
                            .foregroundStyle(.secondary)

                        LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
                            vitalTile("HRV (RMSSD)", value: "\(Int((state.liveRMSSD ?? state.today.hrvMs).rounded())) ms", icon: "waveform.path.ecg")
                            vitalTile("RESTING HR", value: "\(Int(state.today.restingHeartRate)) bpm", icon: "heart.fill")
                            vitalTile("RESP RATE", value: String(format: "%.1f rpm", state.ble.latestRespRate ?? state.today.respiratoryRate), icon: "lungs.fill")
                            vitalTile("SKIN TEMP", value: String(format: "%+.1f°C", state.today.skinTempDeltaC), icon: "thermometer.medium")
                            vitalTile("BLOOD OXYGEN", value: "\(Int(state.today.spo2Percent))%", icon: "drop.fill")
                            vitalTile("DAILY STEPS", value: "\(state.today.dailySteps.formatted())", icon: "figure.walk")
                        }
                    }
                }
                .padding()
            }
            .background(Color(red: 0.06, green: 0.07, blue: 0.09))
            .navigationTitle("OpenWhoop")
            .sheet(isPresented: $showCoachTito) {
                CoachTitoView()
            }
        }
    }

    private var coachTitoPreviewCard: some View {
        let briefing = state.coachBriefing
        return Button {
            showCoachTito = true
        } label: {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 12) {
                    Image("CoachFrenchie")
                        .resizable()
                        .scaledToFill()
                        .frame(width: 54, height: 54)
                        .clipShape(Circle())
                        .overlay(
                            Circle()
                                .stroke(Color(red: 0.16, green: 0.87, blue: 0.56), lineWidth: 2)
                        )

                    VStack(alignment: .leading, spacing: 3) {
                        HStack(spacing: 6) {
                            Text(briefing.coachName)
                                .font(.headline)
                                .foregroundStyle(.primary)
                            Text(briefing.mood.rawValue.uppercased())
                                .font(.caption2.bold())
                                .padding(.horizontal, 7)
                                .padding(.vertical, 2)
                                .background(Color(red: 0.16, green: 0.87, blue: 0.56).opacity(0.2))
                                .foregroundStyle(Color(red: 0.16, green: 0.87, blue: 0.56))
                                .clipShape(Capsule())
                        }
                        Text(briefing.sleepDebrief.headline + " · " + briefing.workoutDebrief.headline)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.caption.bold())
                        .foregroundStyle(.secondary)
                }

                Text(briefing.greeting)
                    .font(.caption)
                    .foregroundStyle(.primary.opacity(0.9))
                    .multilineTextAlignment(.leading)
            }
            .padding()
            .background(Color.white.opacity(0.06))
            .clipShape(RoundedRectangle(cornerRadius: 16))
        }
        .buttonStyle(.plain)
    }

    private var bpHeadlineText: String {
        if let sys = state.bloodPressureInsight.systolicMidpoint,
           let dia = state.bloodPressureInsight.diastolicMidpoint {
            return "\(sys)/\(dia)"
        }
        return "Calibrate"
    }

    private var statusBanner: some View {
        HStack(spacing: 10) {
            Circle()
                .fill(isConnected ? Color.green : Color.orange)
                .frame(width: 8, height: 8)
            Text(state.ble.connectionState.label)
                .font(.caption.weight(.semibold))
            Spacer()
            if state.demoModeEnabled && !isConnected {
                Text("DEMO DATA")
                    .font(.caption2.bold())
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(Color.white.opacity(0.12))
                    .clipShape(Capsule())
            }
            if let pct = state.ble.batteryPercent {
                Text("\(pct)%")
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(Color.white.opacity(0.06))
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }

    private var isConnected: Bool {
        if case .connected = state.ble.connectionState { return true }
        return false
    }

    private var liveBiometricsCard: some View {
        HStack {
            VStack(alignment: .leading, spacing: 4) {
                Text("LIVE HEART RATE")
                    .font(.caption.bold())
                    .foregroundStyle(.secondary)
                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    Text("\(state.ble.liveHeartRate ?? Int(state.today.restingHeartRate))")
                        .font(.system(size: 38, weight: .bold, design: .rounded))
                    Text("bpm")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                Text(state.ble.standardHRStreamActive ? "Streaming via WHOOP 5.0 BLE (0x180D)" : "Pair strap in Strap tab for live BLE")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 6) {
                let target = CorePhysiologyEngine.strainTarget(recovery: state.today.recoveryScore)
                Text("STRAIN TARGET")
                    .font(.caption2.bold())
                    .foregroundStyle(.secondary)
                Text(String(format: "%.1f", target))
                    .font(.title2.bold().monospacedDigit())
                    .foregroundStyle(Color(red: 0.0, green: 0.72, blue: 0.98))
            }
        }
        .padding()
        .background(Color.white.opacity(0.06))
        .clipShape(RoundedRectangle(cornerRadius: 16))
    }

    private func quickHighlightCard(title: String, value: String, subtitle: String, accent: Color) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.caption2.bold())
                .foregroundStyle(.secondary)
            Text(value)
                .font(.title.bold().monospacedDigit())
                .foregroundStyle(accent)
            Text(subtitle)
                .font(.caption2)
                .foregroundStyle(.secondary)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
        .background(Color.white.opacity(0.06))
        .clipShape(RoundedRectangle(cornerRadius: 14))
    }

    private func vitalTile(_ title: String, value: String, icon: String) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Image(systemName: icon)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Text(title)
                    .font(.caption2.bold())
                    .foregroundStyle(.secondary)
            }
            Text(value)
                .font(.title3.bold().monospacedDigit())
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
        .background(Color.white.opacity(0.06))
        .clipShape(RoundedRectangle(cornerRadius: 14))
    }
}

struct MetricRingCard: View {
    let title: String
    let valueText: String
    let progress: Double
    let color: Color

    var body: some View {
        VStack(spacing: 10) {
            ZStack {
                Circle()
                    .stroke(color.opacity(0.18), lineWidth: 8)
                Circle()
                    .trim(from: 0, to: min(1, max(0.02, progress)))
                    .stroke(color, style: StrokeStyle(lineWidth: 8, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                Text(valueText)
                    .font(.headline.bold().monospacedDigit())
            }
            .frame(width: 78, height: 78)

            Text(title)
                .font(.caption2.bold())
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 14)
        .background(Color.white.opacity(0.06))
        .clipShape(RoundedRectangle(cornerRadius: 16))
    }
}
