import Foundation

/// Deterministic sports-science and biometric scoring formulas.
/// Adapted from satayutata/geniemax-core (MIT License).
public enum CorePhysiologyEngine {
    /// Standard normal CDF via erf.
    public static func phi(_ x: Double) -> Double {
        0.5 * (1.0 + erf(x / 2.0.squareRoot()))
    }

    /// Tanaka 2001 HRmax estimate.
    public static func tanakaHRMax(age: Double) -> Double {
        208.0 - 0.7 * age
    }

    /// Heart-rate reserve fraction (Karvonen).
    public static func karvonenHRR(hr: Double, hrMax: Double, hrRest: Double) -> Double {
        guard hrMax > hrRest else { return 0 }
        return (hr - hrRest) / (hrMax - hrRest)
    }

    /// 5-zone index (1...5) by Karvonen %HRR bands.
    public static func heartRateZone(hr: Double, hrMax: Double, hrRest: Double) -> Int {
        let r = karvonenHRR(hr: hr, hrMax: hrMax, hrRest: hrRest)
        switch r {
        case ..<0.6: return 1
        case 0.6..<0.7: return 2
        case 0.7..<0.8: return 3
        case 0.8..<0.9: return 4
        default: return 5
        }
    }

    /// Uth 2004 VO2max estimate from HRmax and resting HR.
    public static func uthVO2Max(hrMax: Double, hrRest: Double) -> Double {
        guard hrRest > 25 else { return 40 }
        return 15.3 * hrMax / hrRest
    }

    /// RMSSD HRV (milliseconds) from beat-to-beat RR intervals (milliseconds).
    public static func rmssd(rrIntervalsMs: [Double]) -> Double? {
        let clean = rrIntervalsMs.filter { $0 >= 300 && $0 <= 2000 }
        guard clean.count >= 5 else { return nil }
        var sumSq = 0.0
        var count = 0
        for i in 1..<clean.count {
            let diff = clean[i] - clean[i - 1]
            // Reject ectopic / motion artifact jumps > 250ms
            if abs(diff) <= 250 {
                sumSq += diff * diff
                count += 1
            }
        }
        guard count >= 4 else { return nil }
        return (sumSq / Double(count)).squareRoot()
    }

    /// SDNN HRV (milliseconds) from beat-to-beat RR intervals.
    public static func sdnn(rrIntervalsMs: [Double]) -> Double? {
        let clean = rrIntervalsMs.filter { $0 >= 300 && $0 <= 2000 }
        guard clean.count >= 5 else { return nil }
        let mean = clean.reduce(0, +) / Double(clean.count)
        let variance = clean.reduce(0) { $0 + ($1 - mean) * ($1 - mean) } / Double(clean.count - 1)
        return variance.squareRoot()
    }

    /// Composite Recovery 0-100 = 100 * Phi(0.55*zHRV - 0.20*zRHR - 0.10*zRR + 0.15*zSleep).
    public static func recovery(
        zHRV: Double,
        zRHR: Double,
        zResp: Double = 0,
        zSleep: Double = 0
    ) -> Double {
        let composite = 0.55 * zHRV - 0.20 * zRHR - 0.10 * zResp + 0.15 * zSleep
        return min(100, max(1, 100.0 * phi(composite)))
    }

    /// Banister TRIMP increment for one interval.
    public static func banisterTRIMP(minutes: Double, hrr: Double, male: Bool) -> Double {
        let x = max(0, min(1, hrr))
        let factor = male ? 0.64 * exp(1.92 * x) : 0.86 * exp(1.67 * x)
        return max(0, minutes) * x * factor
    }

    /// Day Strain on WHOOP's 0-21 logarithmic scale.
    public static func strain(trimp: Double, tau: Double = 140.0) -> Double {
        guard trimp > 0, tau > 0 else { return 0 }
        return min(21.0, max(0.0, 21.0 * (1.0 - exp(-trimp / tau))))
    }

    /// Recommended Day Strain target from morning recovery (0-100).
    public static func strainTarget(recovery: Double) -> Double {
        min(20.0, max(6.0, 8.0 + (recovery / 100.0) * 10.0))
    }

    /// Dynamic sleep need (hours) from baseline, today's strain, and accrued debt.
    public static func sleepNeedHours(baseHours: Double = 7.5, dayStrain: Double, debtHours: Double) -> Double {
        baseHours + (dayStrain / 21.0) * 0.75 + min(max(0, debtHours) * 0.3, 1.5)
    }

    /// Recovery zone color bucket.
    public static func recoveryZone(_ score: Double) -> String {
        if score >= 67 { return "Green" }
        if score >= 34 { return "Yellow" }
        return "Red"
    }
}
