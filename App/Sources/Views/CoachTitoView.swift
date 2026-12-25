import OpenWhoopCore
import SwiftUI

struct CoachTitoView: View {
    @EnvironmentObject var state: AppState
    @Environment(\.dismiss) private var dismiss
    @State private var selectedTopic: CoachTopic = .sleep

    private var briefing: FrenchieBriefing { state.coachBriefing }
    private var activeMessage: CoachMessage { briefing.message(for: selectedTopic) }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    // Coach Tito Hero Header
                    VStack(spacing: 12) {
                        HStack(spacing: 14) {
                            Image("CoachFrenchie")
                                .resizable()
                                .scaledToFill()
                                .frame(width: 84, height: 84)
                                .clipShape(Circle())
                                .overlay(
                                    Circle()
                                        .stroke(Color(red: 0.16, green: 0.87, blue: 0.56), lineWidth: 2.5)
                                )

                            VStack(alignment: .leading, spacing: 6) {
                                HStack(spacing: 8) {
                                    Text(briefing.coachName)
                                        .font(.title2.bold())
                                    Text(briefing.mood.rawValue.uppercased())
                                        .font(.caption2.bold())
                                        .padding(.horizontal, 8)
                                        .padding(.vertical, 3)
                                        .background(moodColor.opacity(0.2))
                                        .foregroundStyle(moodColor)
                                        .clipShape(Capsule())
                                }
                                Text("French Bulldog Sleep & Workout Trainer")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                        }

                        Text(briefing.greeting)
                            .font(.subheadline)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(12)
                            .background(Color.white.opacity(0.06))
                            .clipShape(RoundedRectangle(cornerRadius: 12))
                    }
                    .padding()
                    .background(Color.white.opacity(0.05))
                    .clipShape(RoundedRectangle(cornerRadius: 16))

                    // Interactive Topic Selector ("Ask Tito")
                    VStack(alignment: .leading, spacing: 10) {
                        Text("ASK COACH TITO")
                            .font(.caption.bold())
                            .foregroundStyle(.secondary)

                        LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 8) {
                            ForEach(CoachTopic.allCases) { topic in
                                Button {
                                    withAnimation(.easeInOut(duration: 0.2)) {
                                        selectedTopic = topic
                                    }
                                } label: {
                                    Text(topic.rawValue)
                                        .font(.caption.weight(.semibold))
                                        .multilineTextAlignment(.center)
                                        .frame(maxWidth: .infinity, minHeight: 38)
                                        .padding(.horizontal, 8)
                                        .background(
                                            selectedTopic == topic
                                                ? Color(red: 0.16, green: 0.87, blue: 0.56).opacity(0.22)
                                                : Color.white.opacity(0.06)
                                        )
                                        .foregroundStyle(
                                            selectedTopic == topic
                                                ? Color(red: 0.16, green: 0.87, blue: 0.56)
                                                : .primary
                                        )
                                        .clipShape(RoundedRectangle(cornerRadius: 10))
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }

                    // Active Coaching Response Card
                    debriefCard(activeMessage, accent: moodColor)

                    // Always-Visible Sleep & Workout Debriefs
                    VStack(alignment: .leading, spacing: 10) {
                        Text("TODAY'S DEBRIEFS")
                            .font(.caption.bold())
                            .foregroundStyle(.secondary)

                        debriefCard(briefing.sleepDebrief, accent: Color(red: 0.48, green: 0.65, blue: 1.0))
                        debriefCard(briefing.workoutDebrief, accent: Color(red: 0.0, green: 0.72, blue: 0.98))
                    }
                }
                .padding()
            }
            .background(Color(red: 0.06, green: 0.07, blue: 0.09))
            .navigationTitle("Coach Tito")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }

    private var moodColor: Color {
        switch briefing.mood {
        case .hyped: return Color(red: 0.16, green: 0.87, blue: 0.56)
        case .proud: return Color(red: 0.0, green: 0.72, blue: 0.98)
        case .chill: return .yellow
        case .napTime: return .orange
        }
    }

    private func debriefCard(_ message: CoachMessage, accent: Color) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(message.topic.rawValue.uppercased())
                    .font(.caption2.bold())
                    .foregroundStyle(accent)
                Spacer()
            }
            Text(message.headline)
                .font(.headline)
            Text(message.body)
                .font(.subheadline)
                .foregroundStyle(.secondary)
            Text(message.statPill)
                .font(.caption2.monospacedDigit().weight(.semibold))
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(accent.opacity(0.14))
                .foregroundStyle(accent)
                .clipShape(Capsule())
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
        .background(Color.white.opacity(0.06))
        .clipShape(RoundedRectangle(cornerRadius: 14))
    }
}
