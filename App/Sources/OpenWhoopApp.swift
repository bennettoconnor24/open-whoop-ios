import SwiftUI

@main
struct OpenWhoopApp: App {
    @StateObject private var appState = AppState()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(appState)
                .preferredColorScheme(.dark)
        }
    }
}

struct ContentView: View {
    var body: some View {
        TabView {
            TodayView()
                .tabItem {
                    Label("Today", systemImage: "gauge.with.dots.needle.67percent")
                }

            HealthspanView()
                .tabItem {
                    Label("Healthspan", systemImage: "figure.run.circle.fill")
                }

            BloodPressureView()
                .tabItem {
                    Label("BP", systemImage: "heart.text.square.fill")
                }

            SleepStrainView()
                .tabItem {
                    Label("Trends", systemImage: "chart.xyaxis.line")
                }

            StrapBLEView()
                .tabItem {
                    Label("Strap", systemImage: "dot.radiowaves.left.and.right")
                }
        }
        .tint(Color(red: 0.16, green: 0.87, blue: 0.56))
    }
}
