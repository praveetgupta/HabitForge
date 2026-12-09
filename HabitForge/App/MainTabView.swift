import SwiftUI
import SwiftData

enum AppTab: Hashable {
    case habits, todos, workouts, settings
}

struct MainTabView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(
        filter: #Predicate<Habit> { !$0.isArchived },
        sort: \Habit.sortOrder
    )
    private var habitsForReminders: [Habit]

    @State private var selectedTab: AppTab = .habits
    @State private var todoViewModel: TodoViewModel?
    @State private var showingGlobalQuickAdd = false
    @State private var showingOnboarding = false
    @State private var settings = AppSettings.shared

    var body: some View {
        TabView(selection: $selectedTab) {
            HabitDashboardView()
                .tabItem {
                    Label("Habits", systemImage: "flame.fill")
                }
                .tag(AppTab.habits)

            TodoSidebarView()
                .tabItem {
                    Label("Todos", systemImage: "checklist")
                }
                .tag(AppTab.todos)

            WorkoutDashboardView()
                .tabItem {
                    Label("Workouts", systemImage: "dumbbell.fill")
                }
                .tag(AppTab.workouts)

            SettingsView()
                .tabItem {
                    Label("Settings", systemImage: "gearshape.fill")
                }
                .tag(AppTab.settings)
        }
        // The quick-add sheet stays owned here; the FAB itself lives on each dashboard's
        // root content via `showQuickAdd` in the environment, so pushed screens cover it
        // and it no longer floats over this tab's rows.
        .environment(\.showQuickAdd) { showingGlobalQuickAdd = true }
        .sheet(isPresented: $showingGlobalQuickAdd) {
            // The view model is built up front, below. Creating it inside the button action
            // set `todoViewModel` and `showingGlobalQuickAdd` in the same frame, so this
            // closure captured a nil view model and the sheet came up empty — the two-sheet
            // rule in DEVELOPMENT.md gotcha #1, in a different disguise.
            QuickAddView(viewModel: quickAddViewModel(), defaultDestination: .inbox)
        }
        // Onboarding sits above the tabs on first launch only. The system permission
        // prompt must not pop over it, so notifications are asked for in onDismiss —
        // or right away when there is no onboarding to show.
        .fullScreenCover(isPresented: $showingOnboarding, onDismiss: {
            Task { await requestNotificationPermission() }
        }) {
            OnboardingView()
        }
        .task {
            if todoViewModel == nil {
                todoViewModel = TodoViewModel(modelContext: modelContext)
            }
            markOnboardingDoneForExistingStores()
            showingOnboarding = !settings.hasCompletedOnboarding
            if !showingOnboarding {
                await requestNotificationPermission()
            }
        }
    }

    /// Installs that already have data never chose to skip onboarding — the key simply
    /// did not exist before this version. Treat them as done so only true first runs
    /// see the welcome pages.
    private func markOnboardingDoneForExistingStores() {
        guard !settings.onboardingWasEverDecided else { return }
        let hasData = ((try? modelContext.fetchCount(FetchDescriptor<Habit>())) ?? 0) > 0
            || ((try? modelContext.fetchCount(FetchDescriptor<Todo>())) ?? 0) > 0
            || ((try? modelContext.fetchCount(FetchDescriptor<Routine>())) ?? 0) > 0
        if hasData {
            settings.hasCompletedOnboarding = true
        }
    }

    private func requestNotificationPermission() async {
        let granted = await NotificationService.shared.requestPermission()
        if granted {
            NotificationService.shared.rescheduleAllHabitReminders(habits: habitsForReminders)
        }
    }

    /// The shared todo view model, or a fresh one if the `.task` above has not run yet, so
    /// the quick add sheet can never present without a model. Deliberately does not assign
    /// back to `@State` — that would mutate state during a view update.
    private func quickAddViewModel() -> TodoViewModel {
        todoViewModel ?? TodoViewModel(modelContext: modelContext)
    }
}

#Preview {
    MainTabView()
        .modelContainer(for: Habit.self, inMemory: true)
}
