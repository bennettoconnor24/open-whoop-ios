import Charts
import OpenWhoopCore
import SwiftUI

struct SleepStrainView: View {
    @EnvironmentObject var state: AppState

    private var recent14: [DailyHealthSnapshot] {
        Array(state.snapshots.suffix(14))
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    // Sleep Stages Card
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            Text("LAST NIGHT'S SLEEP")
                                .font(.caption.bold())
                                .foregroundStyle(.secondary)
                            Spacer()
                            Text(String(format: "%.1f hrs", state.today.sleepDurationHours))
                                .font(.headline.monospacedDigit())
                        }

                        let s = state.today.sleepStages
                        let total = max(0.1, s.awakeHours + s.lightHours + s.remHours + s.deepHours)
                        GeometryReader { geo in
                            HStack(spacing: 2) {
                                Rectangle().fill(.gray).frame(width: geo.size.width * (s.awakeHours / total))
                                Rectangle().fill(.blue.opacity(0.6)).frame(width: geo.size.width * (s.lightHours / total))
                                Rectangle().fill(.purple).frame(width: geo.size.width * (s.remHours / total))
                                Rectangle().fill(.indigo).frame(width: geo.size.width * (s.deepHours / total))
                            }
                            .clipShape(Capsule())
                        }
                        .frame(height: 14)

                        HStack {
                            stageLegend("Awake", hrs: s.awakeHours, color: .gray)
                            stageLegend("Light", hrs: s.lightHours, color: .blue.opacity(0.6))
                            stageLegend("REM", hrs: s.remHours, color: .purple)
                            stageLegend("Deep", hrs: s.deepHours, color: .indigo)
                        }
                    }
                    .padding()
                    .background(Color.white.opacity(0.06))
                    .clipShape(RoundedRectangle(cornerRadius: 16))

                    // 14-Day Recovery Chart
                    VStack(alignment: .leading, spacing: 8) {
                        Text("14-DAY RECOVERY (%)")
                            .font(.caption.bold())
                            .foregroundStyle(.secondary)

                        Chart(recent14) { day in
                            LineMark(
                                x: .value("Date", day.date, unit: .day),
                                y: .value("Recovery", day.recoveryScore)
                            )
                            .foregroundStyle(Color(red: 0.16, green: 0.87, blue: 0.56))
                            .interpolationMethod(.catmullRom)

                            PointMark(
                                x: .value("Date", day.date, unit: .day),
                                y: .value("Recovery", day.recoveryScore)
                            )
                            .foregroundStyle(Color(red: 0.16, green: 0.87, blue: 0.56))
                        }
                        .chartYScale(domain: 0...100)
                        .frame(height: 160)
                    }
                    .padding()
                    .background(Color.white.opacity(0.06))
                    .clipShape(RoundedRectangle(cornerRadius: 16))

                    // 14-Day Day Strain Chart
                    VStack(alignment: .leading, spacing: 8) {
                        Text("14-DAY STRAIN (0–21)")
                            .font(.caption.bold())
                            .foregroundStyle(.secondary)

                        Chart(recent14) { day in
                            BarMark(
                                x: .value("Date", day.date, unit: .day),
                                y: .value("Strain", day.dayStrain)
                            )
                            .foregroundStyle(Color(red: 0.0, green: 0.72, blue: 0.98))
                            .cornerRadius(4)
                        }
                        .chartYScale(domain: 0...21)
                        .frame(height: 150)
                    }
                    .padding()
                    .background(Color.white.opacity(0.06))
                    .clipShape(RoundedRectangle(cornerRadius: 16))
                }
                .padding()
            }
            .background(Color(red: 0.06, green: 0.07, blue: 0.09))
            .navigationTitle("Sleep & Strain")
        }
    }

    private func stageLegend(_ name: String, hrs: Double, color: Color) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 4) {
                Circle().fill(color).frame(width: 6, height: 6)
                Text(name).font(.caption2).foregroundStyle(.secondary)
            }
            Text(String(format: "%.1fh", hrs))
                .font(.caption.bold().monospacedDigit())
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
