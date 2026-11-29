import SwiftUI

/// First-run welcome. Shown as a fullScreenCover from MainTabView until
/// `AppSettings.hasCompletedOnboarding` becomes true — finishing or skipping both count,
/// there is no wrong answer here.
struct OnboardingView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var settings = AppSettings.shared
    @State private var page = 0

    private struct Page {
        let symbol: String
        let title: String
        let body: String
    }

    private let pages: [Page] = [
        Page(symbol: "flame.fill",
             title: "Welcome to HabitForge",
             body: "Habits, to-dos and workouts in one app.\nEverything stays on this iPhone: no account, no cloud."),
        Page(symbol: "circle.dashed.inset.filled",
             title: "Build streaks",
             body: "Tap a ring to log a habit.\nLong-press it for notes, stats and more."),
        Page(symbol: "checklist",
             title: "Clear your head",
             body: "Capture into the Inbox, then sort into\nToday, Upcoming, Anytime or Someday."),
        Page(symbol: "dumbbell.fill",
             title: "Log every set",
             body: "Build routines, track PRs, and let last\nsession's weights fill in for you.")
    ]

    private var isLastPage: Bool { page == pages.count - 1 }

    var body: some View {
        ZStack(alignment: .topTrailing) {
            VStack(spacing: 0) {
                TabView(selection: $page) {
                    ForEach(Array(pages.enumerated()), id: \.offset) { index, item in
                        ScrollView {
                            VStack(spacing: 20) {
                                Image(systemName: item.symbol)
                                    .font(.system(size: 56))
                                    .foregroundStyle(Color.accentColor)
                                    .frame(width: 112, height: 112)
                                    .background(Color.accentColor.opacity(0.12), in: Circle())

                                Text(item.title)
                                    .font(.title.bold())
                                    .multilineTextAlignment(.center)

                                Text(item.body)
                                    .font(.body)
                                    .foregroundStyle(.secondary)
                                    .multilineTextAlignment(.center)
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.horizontal, 32)
                            .padding(.top, 96)
                            .padding(.bottom, 40)
                        }
                        .scrollIndicators(.hidden)
                        .tag(index)
                    }
                }
                .tabViewStyle(.page)

                Button {
                    if isLastPage {
                        finish()
                    } else {
                        withAnimation { page += 1 }
                    }
                } label: {
                    Text(isLastPage ? "Get Started" : "Continue")
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 6)
                }
                .buttonStyle(.borderedProminent)
                .padding(.horizontal, 24)
                .padding(.bottom, 24)
                .accessibilityIdentifier(isLastPage ? "onboardingGetStarted" : "onboardingContinue")
            }

            Button("Skip") {
                finish()
            }
            .font(.body.weight(.medium))
            .padding()
            .accessibilityIdentifier("onboardingSkip")
        }
    }

    private func finish() {
        settings.hasCompletedOnboarding = true
        dismiss()
    }
}

#Preview {
    OnboardingView()
}
