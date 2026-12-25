import Foundation

public enum CoachMood: String, Codable, Equatable, Sendable {
    case hyped = "Fired Up"
    case proud = "Proud Pup"
    case chill = "Recovery Mode"
    case napTime = "Nap Patrol"
}

public enum CoachTopic: String, CaseIterable, Identifiable, Sendable {
    case sleep = "How did I sleep?"
    case workout = "How was my workout?"
    case plan = "Should I train hard today?"
    case longevity = "How's my WHOOP Age?"

    public var id: String { rawValue }
}

public struct CoachMessage: Identifiable, Equatable, Sendable {
    public let id: UUID
    public let topic: CoachTopic
    public let headline: String
    public let body: String
    public let statPill: String
    public let mood: CoachMood

    public init(
        id: UUID = UUID(),
        topic: CoachTopic,
        headline: String,
        body: String,
        statPill: String,
        mood: CoachMood
    ) {
        self.id = id
        self.topic = topic
        self.headline = headline
        self.body = body
        self.statPill = statPill
        self.mood = mood
    }
}

public struct FrenchieBriefing: Equatable, Sendable {
    public let coachName: String
    public let mood: CoachMood
    public let greeting: String
    public let sleepDebrief: CoachMessage
    public let workoutDebrief: CoachMessage
    public let trainingAdvice: CoachMessage
    public let longevityNote: CoachMessage

    public func message(for topic: CoachTopic) -> CoachMessage {
        switch topic {
        case .sleep: return sleepDebrief
        case .workout: return workoutDebrief
        case .plan: return trainingAdvice
        case .longevity: return longevityNote
        }
    }
}

/// On-device French Bulldog workout & sleep trainer ("Coach Tito").
/// Turns real WHOOP 5.0 metrics (sleep, HRV, recovery, strain, zones, Healthspan)
/// into playful, specific coaching debriefs—100% local, zero cloud calls.
public enum FrenchieCoachEngine {
    public static let coachName = "Coach Tito"

    public static func makeBriefing(
        today: DailyHealthSnapshot,
        baselineHRV: Double,
        baselineRHR: Double,
        healthspan: HealthspanResult
    ) -> FrenchieBriefing {
        let strainTarget = CorePhysiologyEngine.strainTarget(recovery: today.recoveryScore)
        let mood: CoachMood
        if today.recoveryScore >= 75 {
            mood = .hyped
        } else if today.recoveryScore >= 55 {
            mood = .proud
        } else if today.recoveryScore >= 34 {
            mood = .chill
        } else {
            mood = .napTime
        }

        let greeting: String
        switch mood {
        case .hyped:
            greeting = "*Happy Frenchie snorts* \(Int(today.recoveryScore))% recovery?! Grab your leash, we're chasing PRs today."
        case .proud:
            greeting = "*Ears perked up* Solid \(Int(today.recoveryScore))% recovery. Steady work wins the treats."
        case .chill:
            greeting = "*Gentle grumble* \(Int(today.recoveryScore))% recovery—keep it Zone 2 and save the zoomies for tomorrow."
        case .napTime:
            greeting = "*Curled up on the rug* \(Int(today.recoveryScore))% recovery. Even a stubborn Frenchie knows when to rest."
        }

        let sleepDebrief = buildSleepDebrief(today: today, baselineHRV: baselineHRV, baselineRHR: baselineRHR)
        let workoutDebrief = buildWorkoutDebrief(today: today, strainTarget: strainTarget)
        let trainingAdvice = buildTrainingAdvice(today: today, strainTarget: strainTarget, mood: mood)
        let longevityNote = buildLongevityNote(healthspan: healthspan)

        return FrenchieBriefing(
            coachName: coachName,
            mood: mood,
            greeting: greeting,
            sleepDebrief: sleepDebrief,
            workoutDebrief: workoutDebrief,
            trainingAdvice: trainingAdvice,
            longevityNote: longevityNote
        )
    }

    private static func buildSleepDebrief(
        today: DailyHealthSnapshot,
        baselineHRV: Double,
        baselineRHR: Double
    ) -> CoachMessage {
        let hrs = today.sleepDurationHours
        let restorative = today.sleepStages.restorativeHours
        let hrvDelta = Int((today.hrvMs - baselineHRV).rounded())
        let rhrDelta = Int((today.restingHeartRate - baselineRHR).rounded())
        let hrvSign = hrvDelta >= 0 ? "+\(hrvDelta)" : "\(hrvDelta)"
        let rhrSign = rhrDelta >= 0 ? "+\(rhrDelta)" : "\(rhrDelta)"
        let pill = String(format: "%.1fh sleep · %.1fh REM+Deep · HRV %d ms", hrs, restorative, Int(today.hrvMs))

        if hrs >= 7.5 && today.sleepPerformance >= 85 {
            return CoachMessage(
                topic: .sleep,
                headline: "Olympic-level snoozing",
                body: String(format: "*Approving snore* You logged %.1f hours with %.1f hours of REM + Deep and %.0f%% sleep consistency. HRV came in at %d ms (%@ vs baseline) and RHR at %d bpm (%@). That's gold-medal Frenchie napping.", hrs, restorative, today.sleepConsistencyPercent, Int(today.hrvMs), hrvSign, Int(today.restingHeartRate), rhrSign),
                statPill: pill,
                mood: .proud
            )
        } else if hrs >= 6.5 {
            return CoachMessage(
                topic: .sleep,
                headline: "Decent shut-eye, room for a power nap",
                body: String(format: "You got %.1f hours (%.1f hours restorative REM + Deep) with HRV at %d ms (%@ vs baseline). Not bad—hit the pillow 30 minutes earlier tonight so your recovery climbs back into the green.", hrs, restorative, Int(today.hrvMs), hrvSign),
                statPill: pill,
                mood: .chill
            )
        } else {
            return CoachMessage(
                topic: .sleep,
                headline: "Short night—mandatory nap patrol",
                body: String(format: "*Judgy Frenchie side-eye* Only %.1f hours of sleep and %.1f hours restorative. Your HRV is %d ms (%@ vs baseline) and RHR is %d bpm (%@). Prioritize an early bedtime tonight—no late-night scrolling.", hrs, restorative, Int(today.hrvMs), hrvSign, Int(today.restingHeartRate), rhrSign),
                statPill: pill,
                mood: .napTime
            )
        }
    }

    private static func buildWorkoutDebrief(
        today: DailyHealthSnapshot,
        strainTarget: Double
    ) -> CoachMessage {
        let strain = today.dayStrain
        let z45 = Int(today.zone4To5Minutes.rounded())
        let z13 = Int(today.zone1To3Minutes.rounded())
        let strength = Int(today.strengthMinutes.rounded())
        let pill = String(format: "Strain %.1f / %.1f target · %d min Z4–5", strain, strainTarget, z45)

        let strengthBonus = strength >= 20 ? " Plus \(strength) min of strength work—respect the muscle!" : ""

        if strain > strainTarget + 2.0 {
            return CoachMessage(
                topic: .workout,
                headline: "Full zoomies—you went past target",
                body: String(format: "*Panting happily* You crushed %.1f strain against a %.1f target (%d min in Zones 1–3, %d min in Zones 4–5, %d kcal).%@ Hydrate, eat protein, and earn that recovery tonight.", strain, strainTarget, z13, z45, Int(today.activeCalories), strengthBonus),
                statPill: pill,
                mood: .hyped
            )
        } else if strain >= strainTarget - 2.0 {
            return CoachMessage(
                topic: .workout,
                headline: "Right in the sweet spot",
                body: String(format: "*Tail wag* Nailed %.1f strain vs your %.1f target with %d min aerobic (Z1–3) and %d min high-intensity (Z4–5).%@ That's the exact stimulus that builds fitness without wrecking tomorrow's HRV.", strain, strainTarget, z13, z45, strengthBonus),
                statPill: pill,
                mood: .proud
            )
        } else {
            return CoachMessage(
                topic: .workout,
                headline: "Light paws so far today",
                body: String(format: "You're at %.1f strain (target %.1f) with %d steps and %d min in Zones 1–3.%@ If you've got gas in the tank, a brisk 30-minute walk or lifting session will put you right on pace.", strain, strainTarget, today.dailySteps, z13, strengthBonus),
                statPill: pill,
                mood: .chill
            )
        }
    }

    private static func buildTrainingAdvice(
        today: DailyHealthSnapshot,
        strainTarget: Double,
        mood: CoachMood
    ) -> CoachMessage {
        let pill = String(format: "Recovery %d%% · Target Strain %.1f", Int(today.recoveryScore), strainTarget)
        if today.recoveryScore >= 67 {
            return CoachMessage(
                topic: .plan,
                headline: "Green light—go get it",
                body: String(format: "Your nervous system is primed at %d%% recovery. Aim for %.1f strain today: intervals, heavy lifts, or a tempo run are all on the menu. I'll be supervising from the sideline.", Int(today.recoveryScore), strainTarget),
                statPill: pill,
                mood: .hyped
            )
        } else if today.recoveryScore >= 34 {
            return CoachMessage(
                topic: .plan,
                headline: "Moderate effort—stay aerobic",
                body: String(format: "At %d%% recovery, cap strain around %.1f. Stick to Zone 2 cardio, mobility, or controlled strength sets rather than red-lining.", Int(today.recoveryScore), strainTarget),
                statPill: pill,
                mood: .chill
            )
        } else {
            return CoachMessage(
                topic: .plan,
                headline: "Active recovery only",
                body: String(format: "Recovery is %d%%—take my expert Frenchie advice: easy walk, stretching, water, and an early bedtime. Pushing hard today just digs a deeper hole.", Int(today.recoveryScore)),
                statPill: pill,
                mood: .napTime
            )
        }
    }

    private static func buildLongevityNote(healthspan: HealthspanResult) -> CoachMessage {
        let pill = String(format: "WHOOP Age %.1f (%+.1f yrs) · %.1fx %@", healthspan.whoopAge, healthspan.ageDeltaYears, healthspan.paceOfAging, healthspan.paceLabel)
        let biggestOpportunity = healthspan.contributions.max(by: { $0.ageImpactYears < $1.ageImpactYears })
        let tip = biggestOpportunity.map { "Biggest lever right now: \($0.title) (\($0.currentValueFormatted) vs \($0.targetFormatted))." } ?? ""

        if healthspan.ageDeltaYears <= 0 {
            return CoachMessage(
                topic: .longevity,
                headline: "Aging like a champion pup",
                body: String(format: "Your WHOOP Age is %.1f (%.1f years younger than your chronological age) with a %.1fx %@ pace. %@", healthspan.whoopAge, abs(healthspan.ageDeltaYears), healthspan.paceOfAging, healthspan.paceLabel.lowercased(), tip),
                statPill: pill,
                mood: .proud
            )
        } else {
            return CoachMessage(
                topic: .longevity,
                headline: "Let's shave off a few years",
                body: String(format: "WHOOP Age is %.1f (%+.1f years vs chronological age). %@", healthspan.whoopAge, healthspan.ageDeltaYears, tip),
                statPill: pill,
                mood: .chill
            )
        }
    }
}
