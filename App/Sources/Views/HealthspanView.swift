import OpenWhoopCore
import SwiftUI

struct HealthspanView: View {
    @EnvironmentObject var state: AppState
    @State private var showProfileEditor = false

    private var hs: HealthspanResult { state.healthspan }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    // Hero WHOOP Age Card
                    VStack(spacing: 12) {
                        HStack {
                            VStack(alignment: .leading, spacing: 4) {
                                Text("WHOOP AGE")
                                    .font(.caption.bold())
                                    .foregroundStyle(.secondary)
                                Text(String(format: "%.1f", hs.whoopAge))
                                    .font(.system(size: 52, weight: .bold, design: .rounded))
                                    .foregroundStyle(hs.ageDeltaYears <= 0 ? Color(red: 0.16, green: 0.87, blue: 0.56) : .orange)
                                Text(String(format: "%+.1f years vs chronological age (%.0f)", hs.ageDeltaYears, hs.chronologicalAge))
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            VStack(alignment: .trailing, spacing: 4) {
                                Text("PACE OF AGING")
                                    .font(.caption2.bold())
                                    .foregroundStyle(.secondary)
                                Text(String(format: "%.1fx", hs.paceOfAging))
                                    .font(.title.bold().monospacedDigit())
                                    .foregroundStyle(paceColor)
                                Text(hs.paceLabel.uppercased())
                                    .font(.caption2.bold())
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 3)
                                    .background(paceColor.opacity(0.2))
                                    .foregroundStyle(paceColor)
                                    .clipShape(Capsule())
                            }
                        }

                        // Pace Scale (-1.0x to 3.0x)
                        VStack(spacing: 4) {
                            GeometryReader { geo in
                                ZStack(alignment: .leading) {
                                    LinearGradient(
                                        colors: [.green, .cyan, .yellow, .orange, .red],
                                        startPoint: .leading,
                                        endPoint: .trailing
                                    )
                                    .frame(height: 8)
                                    .clipShape(Capsule())

                                    let norm = min(1.0, max(0.0, (hs.paceOfAging + 1.0) / 4.0))
                                    Circle()
                                        .fill(.white)
                                        .frame(width: 14, height: 14)
                                        .offset(x: geo.size.width * norm - 7)
                                }
                            }
                            .frame(height: 14)

                            HStack {
                                Text("-1.0x").font(.caption2).foregroundStyle(.secondary)
                                Spacer()
                                Text("1.0x Steady").font(.caption2).foregroundStyle(.secondary)
                                Spacer()
                                Text("3.0x").font(.caption2).foregroundStyle(.secondary)
                            }
                        }

                        Text("Calculated from \(hs.windowDaysUsed)-day rolling averages across 9 longevity markers (WHOOP 2025 Healthspan White Paper methodology).")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                    .padding()
                    .background(Color.white.opacity(0.06))
                    .clipShape(RoundedRectangle(cornerRadius: 16))

                    // 9 Contributor Metrics
                    VStack(alignment: .leading, spacing: 10) {
                        Text("9 LONGEVITY CONTRIBUTORS")
                            .font(.caption.bold())
                            .foregroundStyle(.secondary)

                        ForEach(hs.contributions) { item in
                            contributorRow(item)
                        }
                    }
                }
                .padding()
            }
            .background(Color(red: 0.06, green: 0.07, blue: 0.09))
            .navigationTitle("Healthspan")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Profile") { showProfileEditor = true }
                }
            }
            .sheet(isPresented: $showProfileEditor) {
                ProfileEditorSheet(profile: $state.profile)
            }
        }
    }

    private var paceColor: Color {
        if hs.paceOfAging < 0.85 { return Color(red: 0.16, green: 0.87, blue: 0.56) }
        if hs.paceOfAging <= 1.15 { return .cyan }
        return .orange
    }

    private func contributorRow(_ item: HealthspanMetricContribution) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(item.title)
                        .font(.subheadline.weight(.semibold))
                    Text("\(item.currentValueFormatted) · Target \(item.targetFormatted)")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Text(String(format: "%+.1f yrs", item.ageImpactYears))
                    .font(.subheadline.bold().monospacedDigit())
                    .foregroundStyle(item.ageImpactYears <= 0 ? Color(red: 0.16, green: 0.87, blue: 0.56) : .orange)
            }

            ProgressView(value: item.progress)
                .tint(item.ageImpactYears <= 0 ? Color(red: 0.16, green: 0.87, blue: 0.56) : .orange)
        }
        .padding()
        .background(Color.white.opacity(0.06))
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }
}

private struct ProfileEditorSheet: View {
    @Binding var profile: UserProfile
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                Section("Biometrics (Used for WHOOP Age & Zones)") {
                    Stepper("Chronological Age: \(Int(profile.age))", value: $profile.age, in: 18...90)
                    Picker("Biological Sex", selection: $profile.sex) {
                        ForEach(BiologicalSex.allCases, id: \.self) { sex in
                            Text(sex.rawValue).tag(sex)
                        }
                    }
                    HStack {
                        Text("Lean Body Mass %")
                        Spacer()
                        Text(String(format: "%.1f%%", profile.leanBodyMassPercent))
                            .monospacedDigit()
                    }
                    Slider(value: $profile.leanBodyMassPercent, in: 55...95, step: 0.5)
                }
            }
            .navigationTitle("Healthspan Profile")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }
}
