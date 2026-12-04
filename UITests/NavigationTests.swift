import XCTest

final class NavigationTests: XCTestCase {
  let app = XCUIApplication()
  override func setUp() {
    continueAfterFailure = false
    app.launch()
  }
  func capture(_ name: String) {
    let a = XCTAttachment(screenshot: app.screenshot())
    a.name = name
    a.lifetime = .keepAlways
    add(a)
  }
  /// The home header card: one button that carries the full name and opens Account.
  func homeHeader(_ fullName: String, timeout: TimeInterval) -> Bool {
    let card = app.buttons["my-profile"]
    return card.waitForExistence(timeout: timeout) && card.label.contains(fullName)
  }
  /// Scrolls until the element is on screen (lists build rows lazily), then returns it.
  @discardableResult func reveal(_ element: XCUIElement) -> XCUIElement {
    var tries = 0
    while !(element.exists && element.isHittable) && tries < 6 {
      app.swipeUp(velocity: .slow)
      tries += 1
    }
    XCTAssertTrue(element.exists, "Not found: \(element)")
    return element
  }
  /// Class page sections start collapsed; opens one by its title.
  func open(_ section: String) {
    let header = app.buttons["section-\(section)"]
    // Rows are built lazily: scroll back to the top, then down until the header exists.
    if !header.waitForExistence(timeout: 3) {
      for _ in 0..<3 { app.swipeDown(velocity: .fast) }
      reveal(header)
    }
    XCTAssertTrue(header.exists, "No section \(section)")
    reveal(header)
    if header.value as? String != "Expanded" { header.tap() }
  }
  /// One email that is both a trainer and a learner: "Switch role" on My Classes swaps the
  /// classes and tabs to the other role, and back.
  func testSwitchRoleShowsEachRolesClasses() {
    let demo = app.buttons["demo"]
    XCTAssertTrue(demo.waitForExistence(timeout: 15))
    demo.tap()
    app.buttons["As a trainer"].tap()
    let switcher = app.buttons["view-as"]
    XCTAssertTrue(switcher.waitForExistence(timeout: 10))
    XCTAssertTrue(app.buttons["Payout"].firstMatch.exists)
    capture("10-switch-role-trainer")
    switcher.tap()
    app.buttons["Learner"].firstMatch.tap()
    XCTAssertTrue(app.buttons["Certificates"].firstMatch.waitForExistence(timeout: 10))
    XCTAssertFalse(app.buttons["Payout"].exists)
    XCTAssertTrue(switcher.label.contains("Learner"))
    capture("11-switch-role-learner")
    switcher.tap()
    app.buttons["Trainer"].firstMatch.tap()
    XCTAssertTrue(app.buttons["Payout"].firstMatch.waitForExistence(timeout: 10))
  }
  func testLearnerAndTrainerNavigation() {
    let demo = app.buttons["demo"]
    XCTAssertTrue(demo.waitForExistence(timeout: 15))
    demo.tap()
    app.buttons["As a learner"].tap()
    XCTAssertTrue(homeHeader("Jamie Lim", timeout: 10))
    capture("01-learner-today")
    app.buttons["My Classes"].firstMatch.tap()
    XCTAssertTrue(app.staticTexts["Responsible Generative AI Basics"].waitForExistence(timeout: 10))
    capture("02-courseware")
    app.staticTexts["Responsible Generative AI Basics"].firstMatch.tap()
    open("Courseware")
    XCTAssertTrue(app.buttons["Learner Guide"].waitForExistence(timeout: 5))
    XCTAssertFalse(app.buttons["Trainer Slides"].exists)
    capture("03-course-detail")
    app.buttons["Calendar"].firstMatch.tap()
    XCTAssertTrue(app.buttons["Calendar"].firstMatch.waitForExistence(timeout: 5))
    XCTAssertTrue(app.buttons["Calendar"].firstMatch.isSelected)
    if app.buttons["Jump to next class"].exists { app.buttons["Jump to next class"].tap() }
    capture("04-calendar")
    app.buttons["Account"].firstMatch.tap()
    reveal(app.buttons["Exit demo"]).tap()
    XCTAssertTrue(demo.waitForExistence(timeout: 5))
    demo.tap()
    app.buttons["As a trainer"].tap()
    XCTAssertTrue(homeHeader("Alex Tan", timeout: 5))
    capture("05-trainer-today")
    app.buttons["My Classes"].firstMatch.tap()
    app.staticTexts["Responsible Generative AI Basics"].firstMatch.tap()
    open("Courseware")
    XCTAssertTrue(reveal(app.buttons["Trainer Slides"]).exists)
    capture("06-trainer-materials")
  }
  /// Walks the class tools added for TIA TMS in sample mode: in-app PDF, QR check-in,
  /// assessment, course feedback, profile and theme (learner); attendance and grading (trainer).
  func testClassToolsInSampleMode() {
    let demo = app.buttons["demo"]
    XCTAssertTrue(demo.waitForExistence(timeout: 15))
    demo.tap()
    app.buttons["As a learner"].tap()
    app.buttons["My Classes"].firstMatch.tap()
    app.staticTexts["Responsible Generative AI Basics"].firstMatch.tap()

    // Courseware opens in the in-app PDF reader.
    open("Courseware")
    XCTAssertTrue(app.buttons["Learner Guide"].waitForExistence(timeout: 10))
    app.buttons["Learner Guide"].tap()
    XCTAssertTrue(app.buttons["Open in browser"].waitForExistence(timeout: 10))
    XCTAssertTrue(app.buttons["download-document"].exists)
    capture("07-pdf-reader")
    app.buttons["Done"].tap()

    // QR check-in marks the session present.
    open("E-Attendance")
    reveal(app.buttons["scan-checkin"]).tap()
    XCTAssertTrue(app.buttons["sample-checkin"].waitForExistence(timeout: 10))
    app.buttons["sample-checkin"].tap()
    XCTAssertTrue(app.staticTexts["You are checked in. (Sample)"].waitForExistence(timeout: 10))
    app.buttons["OK"].tap()
    XCTAssertTrue(app.staticTexts["Present"].waitForExistence(timeout: 5))
    capture("08-attendance-learner")

    // The class quiz section opens the sample quiz.
    open("Lesson")
    reveal(app.buttons["sample-quiz"]).tap()
    XCTAssertTrue(app.staticTexts["Question 1 of 3"].waitForExistence(timeout: 10))
    app.buttons["quiz-close"].tap()

    // Assessment screen.
    open("Assessment")
    reveal(app.staticTexts["Written Assessment"].firstMatch).tap()
    XCTAssertTrue(app.buttons["submit-file"].waitForExistence(timeout: 10))
    capture("09-assessment")
    app.navigationBars.buttons.firstMatch.tap()

    // Assessment Summary Record: signing always opens the pad; Sign needs a drawn signature.
    open("Assessment Summary Record")
    reveal(app.buttons["sign-summary-record"]).tap()
    XCTAssertTrue(app.navigationBars["Sign Summary Record"].waitForExistence(timeout: 5))
    let confirm = app.buttons["confirm-signature"]
    XCTAssertFalse(confirm.isEnabled)
    let pad = app.descendants(matching: .any)["signature-pad"]
    XCTAssertTrue(pad.waitForExistence(timeout: 5))
    pad.coordinate(withNormalizedOffset: CGVector(dx: 0.2, dy: 0.6))
      .press(forDuration: 0.05, thenDragTo: pad.coordinate(withNormalizedOffset: CGVector(dx: 0.8, dy: 0.4)))
    XCTAssertTrue(confirm.isEnabled)
    capture("10a-sign-summary-record")
    confirm.tap()
    XCTAssertTrue(app.staticTexts["Signed in the sample only. Sign in with your account to sign your record."].waitForExistence(timeout: 5))

    // Course feedback: required ratings, then sent.
    open("Course Feedback & TRAQOM Survey")
    reveal(app.buttons["course-feedback"]).tap()
    XCTAssertTrue(app.buttons["send-feedback"].waitForExistence(timeout: 10))
    reveal(app.buttons["5 of 5 for The trainer explained clearly"]).tap()
    reveal(app.buttons["4 of 5 for The courseware was useful"]).tap()
    capture("10-course-feedback")
    reveal(app.buttons["send-feedback"]).tap()
    XCTAssertTrue(
      app.staticTexts["Course feedback sent. Thank you."].waitForExistence(timeout: 10))

    // Profile edit and theme.
    app.buttons["Account"].firstMatch.tap()
    XCTAssertTrue(app.textFields["profile-name"].waitForExistence(timeout: 5))
    capture("11-profile")
    reveal(app.buttons["save-profile"]).tap()
    XCTAssertTrue(app.staticTexts["Profile saved."].waitForExistence(timeout: 5))
    app.buttons["OK"].tap()
    XCTAssertTrue(app.segmentedControls["appearance"].exists || app.staticTexts["Appearance"].exists)
    reveal(app.buttons["Exit demo"]).tap()

    // Trainer: attendance sheet with QR and manual marking, then grading.
    XCTAssertTrue(demo.waitForExistence(timeout: 5))
    demo.tap()
    app.buttons["As a trainer"].tap()
    app.buttons["My Classes"].firstMatch.tap()
    app.staticTexts["Responsible Generative AI Basics"].firstMatch.tap()
    open("Courseware")
    XCTAssertTrue(app.buttons["Lesson Plan"].waitForExistence(timeout: 10))
    open("E-Attendance")
    XCTAssertFalse(app.buttons["scan-checkin"].exists)
    reveal(app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH 'Day 1'")).firstMatch)
      .tap()
    XCTAssertTrue(app.buttons["show-qr"].waitForExistence(timeout: 10))
    app.buttons["show-qr"].tap()
    XCTAssertTrue(app.staticTexts["Scan to check in"].waitForExistence(timeout: 5))
    capture("12-trainer-qr")
    app.buttons["close-qr"].tap()
    capture("13-trainer-attendance")
    reveal(app.buttons["save-attendance"]).tap()
    let saved = expectation(
      for: NSPredicate(format: "label == 'Saved'"), evaluatedWith: app.buttons["save-attendance"])
    wait(for: [saved], timeout: 5)
    app.navigationBars.buttons.firstMatch.tap()
    open("Assessment Grading")
    reveal(app.buttons["grading"]).tap()
    XCTAssertTrue(app.staticTexts["Jamie Lim (sample)"].waitForExistence(timeout: 5))
    capture("14-trainer-grading")
    app.navigationBars.buttons.firstMatch.tap()
    // Trainer-only sections: Publish switches and the feedback summary; no learner surveys.
    open("Assessment")
    XCTAssertTrue(reveal(app.switches["publish-writtenAssessment"]).exists)
    XCTAssertFalse(app.buttons["section-Course Feedback & TRAQOM Survey"].exists)
    open("Post Course Feedback Summary")
    XCTAssertTrue(reveal(app.staticTexts["Overall average"]).exists)
    capture("15-trainer-feedback-summary")
    // Trainer tabs.
    app.buttons["Payout"].firstMatch.tap()
    XCTAssertTrue(app.staticTexts["Total paid"].waitForExistence(timeout: 5))
    app.buttons["Hours"].firstMatch.tap()
    XCTAssertTrue(app.navigationBars.firstMatch.waitForExistence(timeout: 5))
  }

  /// A quiz QR code link: arrives while signed out, waits for sign-in, then the quiz opens.
  /// Answers every question, checks the marked result, retakes, and sees the last score next time.
  func testQuizLinkOpensQuizInSampleMode() {
    let link = URL(
      string: "https://lms-tms.tertiaryinfotech.com/quiz/3f2a1b4c-5d6e-4f70-8a9b-0c1d2e3f4a5b/sample-quiz")!
    let demo = app.buttons["demo"]
    XCTAssertTrue(demo.waitForExistence(timeout: 15))
    app.open(link)
    XCTAssertTrue(app.staticTexts["quiz-pending"].waitForExistence(timeout: 15))
    capture("15-quiz-sign-in-first")
    reveal(demo).tap()
    app.buttons["As a learner"].tap()

    // First attempt: straight to question 1.
    XCTAssertTrue(app.staticTexts["Question 1 of 3"].waitForExistence(timeout: 15))
    XCTAssertFalse(app.buttons["quiz-next"].isEnabled)
    app.buttons["quiz-option-1"].tap()
    capture("16-quiz-question")
    app.buttons["quiz-next"].tap()
    XCTAssertTrue(app.staticTexts["Question 2 of 3"].waitForExistence(timeout: 5))
    app.buttons["quiz-option-2"].tap()
    app.buttons["quiz-next"].tap()
    XCTAssertTrue(app.staticTexts["Question 3 of 3"].waitForExistence(timeout: 5))
    XCTAssertFalse(app.buttons["quiz-next"].exists)
    app.buttons["quiz-option-2"].tap()
    app.buttons["quiz-submit"].tap()

    // Result: 2 of 3, with the wrong one marked and its correct option shown.
    XCTAssertTrue(app.staticTexts["2 / 3"].waitForExistence(timeout: 10))
    capture("17-quiz-result")
    XCTAssertTrue(reveal(app.staticTexts["Question 2 · Incorrect"]).exists)
    XCTAssertTrue(app.staticTexts["Question 1 · Correct"].exists)
    capture("18-quiz-review")
    reveal(app.buttons["quiz-done"]).tap()
    XCTAssertTrue(homeHeader("Jamie Lim", timeout: 10))

    // Scanned from the class page: the same quiz now shows the last score first.
    app.buttons["My Classes"].firstMatch.tap()
    app.staticTexts["Responsible Generative AI Basics"].firstMatch.tap()
    open("E-Attendance")
    reveal(app.buttons["scan-checkin"]).tap()
    let field = app.textFields["scan-link"]
    XCTAssertTrue(field.waitForExistence(timeout: 10))
    field.tap()
    field.typeText(link.absoluteString)
    XCTAssertEqual(app.buttons["scan-link-go"].label, "Open quiz")
    app.buttons["scan-link-go"].tap()
    XCTAssertTrue(app.staticTexts["2 / 3"].waitForExistence(timeout: 15))
    XCTAssertTrue(app.buttons["quiz-retake"].exists)
    capture("19-quiz-last-score")
    app.buttons["quiz-retake"].tap()
    XCTAssertTrue(app.staticTexts["Question 1 of 3"].waitForExistence(timeout: 5))
    app.buttons["quiz-option-1"].tap()
    app.buttons["quiz-next"].tap()
    app.buttons["quiz-option-0"].tap()
    app.buttons["quiz-next"].tap()
    app.buttons["quiz-option-2"].tap()
    app.buttons["quiz-submit"].tap()
    XCTAssertTrue(app.staticTexts["3 / 3"].waitForExistence(timeout: 10))
    reveal(app.buttons["quiz-done"]).tap()
    XCTAssertFalse(app.buttons["quiz-done"].waitForExistence(timeout: 2))

    // Already signed in when the link arrives: the quiz opens at once.
    app.launchEnvironment["DEMO_ROLE"] = "learner"
    app.open(link)
    XCTAssertTrue(app.staticTexts["Question 1 of 3"].waitForExistence(timeout: 15))
    XCTAssertTrue(app.staticTexts["SAMPLE QUIZ"].exists)
    app.buttons["quiz-close"].tap()
    XCTAssertTrue(homeHeader("Jamie Lim", timeout: 10))
  }

  /// Sign-in length on the sign-in screen and in Account; Face ID locks the app when it goes
  /// to the background and unlocks it. Run with the simulator enrolled in Face ID and a host
  /// loop answering the prompts (see release/STATUS.md, build 13).
  func testFaceIDLockAndSessionLength() {
    let length = app.buttons["login-session-length"]
    XCTAssertTrue(length.waitForExistence(timeout: 15))
    capture("20-sign-in-stay-signed-in")
    length.tap()
    XCTAssertTrue(app.buttons["7 days"].waitForExistence(timeout: 5))
    app.buttons["7 days"].tap()
    XCTAssertTrue(length.label.contains("7 days"), length.label)

    app.buttons["demo"].tap()
    app.buttons["As a learner"].tap()
    app.buttons["Account"].firstMatch.tap()
    let picker = reveal(app.buttons["session-length"])
    XCTAssertTrue(picker.label.contains("7 days"), picker.label)
    let toggle = reveal(app.switches["biometric-lock"])
    // Start from off (a device setting that can survive an earlier run).
    if toggle.value as? String == "1" { toggle.switches.firstMatch.tap() }
    capture("21-account-sign-in-security")
    // Turning it on asks for Face ID first; the host loop matches the face.
    toggle.switches.firstMatch.tap()
    // First use: iOS asks to allow Face ID for the app.
    let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
    for alertApp in [app, springboard] {
      let ok = alertApp.alerts.buttons["OK"]
      if ok.waitForExistence(timeout: 3) { ok.tap() }
    }
    let on = NSPredicate(format: "value == '1'")
    expectation(for: on, evaluatedWith: toggle)
    waitForExpectations(timeout: 20)
    capture("22-face-id-on")

    // Going to the background locks the app; coming back asks for Face ID and unlocks.
    XCUIDevice.shared.press(.home)
    sleep(2)
    app.activate()
    let unlock = app.buttons["unlock"]
    XCTAssertTrue(unlock.waitForExistence(timeout: 5), "The app did not lock")
    capture("23-locked")
    let gone = NSPredicate(format: "exists == false")
    expectation(for: gone, evaluatedWith: unlock)
    waitForExpectations(timeout: 30)
    XCTAssertTrue(app.switches["biometric-lock"].waitForExistence(timeout: 5))
    capture("24-unlocked")

    // Put the device settings back for the other tests.
    app.switches["biometric-lock"].switches.firstMatch.tap()
    reveal(app.buttons["session-length"]).tap()
    app.buttons["30 days"].tap()
  }

  /// App Review path (Guideline 2.1(a)): every account type opens from "Try a demo" with sample
  /// data, and the Admin sign-in page offers the admin demo to anyone without an admin account.
  func testDemoCoversEveryAccountType() {
    let demo = app.buttons["demo"]
    for (role, name) in [("learner", "As a learner"), ("trainer", "As a trainer"),
                         ("developer", "As a developer"), ("admin", "As an admin")] {
      XCTAssertTrue(demo.waitForExistence(timeout: 15))
      demo.tap()
      app.buttons[name].tap()
      XCTAssertTrue(
        app.staticTexts["SAMPLE DATA · \(role.uppercased()) DEMO"].waitForExistence(timeout: 10))
      if role == "developer" || role == "admin" {
        app.buttons["Courses"].firstMatch.tap()
        XCTAssertTrue(
          app.staticTexts.containing(NSPredicate(format: "label CONTAINS '(sample)'")).firstMatch
            .waitForExistence(timeout: 10), "No sample courses for \(role)")
      }
      capture("30-demo-\(role)")
      app.buttons["Account"].firstMatch.tap()
      reveal(app.buttons["Exit demo"]).tap()
    }
    // Admin sign-in > "Try the admin demo".
    XCTAssertTrue(app.buttons["Admin sign-in"].waitForExistence(timeout: 10))
    app.buttons["Admin sign-in"].tap()
    let adminDemo = app.buttons["admin-demo"]
    XCTAssertTrue(adminDemo.waitForExistence(timeout: 5))
    capture("31-admin-sign-in-demo-link")
    adminDemo.tap()
    XCTAssertTrue(app.staticTexts["SAMPLE DATA · ADMIN DEMO"].waitForExistence(timeout: 10))
  }
}
