import XCTest

extension XCUIApplication {
    /// Launches with onboarding marked done. Every test that is not about the welcome
    /// flow goes through here so the full-screen cover cannot sit on top of whatever
    /// the test is exercising. Extra arguments stack on top (demo data, store reset).
    static func launched(extraArguments: [String] = []) -> XCUIApplication {
        let app = XCUIApplication()
        var args = ["-settings.hasCompletedOnboarding", "YES"] + extraArguments
        // A test run can inject extra launch arguments through its own environment —
        // the light-appearance and large-type screenshot passes use this.
        if let injected = ProcessInfo.processInfo.environment["HABITFORGE_UI_ARGS"]
            ?? ProcessInfo.processInfo.environment["TEST_RUNNER_HABITFORGE_UI_ARGS"],
           !injected.isEmpty {
            args += injected.split(separator: " ").map(String.init)
        }
        app.launchArguments = args
        app.launch()
        return app
    }
}
