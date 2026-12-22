import AppKit
import XCTest
@testable import NoteIt

/// A dismissal animation that completes after Quick Capture was shown again must not hide it.
@MainActor
final class QuickCaptureDismissalTests: XCTestCase {
    private var panel: NSPanel!

    override func setUp() {
        panel = NSPanel(contentRect: NSRect(x: 0, y: 0, width: 40, height: 40), styleMask: [.borderless],
                        backing: .buffered, defer: true)
        panel.isReleasedWhenClosed = false
    }

    override func tearDown() {
        panel.orderOut(nil)
        panel = nil
        QuickCaptureVisibility.shared.isCapturing = false
    }

    func testCaptureLinkResumesAndKeepsVisibleDraft() async throws {
        guard ProcessInfo.processInfo.environment["NOTEIT_DATA_DIR"]?.isEmpty == false else {
            throw XCTSkip("Run with a scratch library to exercise the native panel")
        }
        let controller = QuickCaptureController()
        defer { controller.discard() }
        let registry = URLRouteRegistry()
        registry.registerQuickCapture { controller.presentFromLink() }
        let present = try XCTUnwrap(registry.handler(for: "quick-capture"))
        let link = try XCTUnwrap(URL(string: "noteit://quick-capture"))
        present(link)
        controller.model.body = "Draft in progress"
        let generation = controller.presentationGeneration
        present(link)
        XCTAssertTrue(controller.isVisible)
        XCTAssertEqual(controller.presentationGeneration, generation)
        controller.dismiss()
        present(link)
        try await Task.sleep(for: .milliseconds(300))
        XCTAssertTrue(controller.isVisible)
        XCTAssertEqual(controller.model.body, "Draft in progress")
        XCTAssertEqual(controller.presentationGeneration, generation + 1)
    }

    func testStaleDismissalKeepsReopenedPanel() {
        let controller = QuickCaptureController()
        controller.beginPresentation()
        panel.orderFront(nil)
        let dismissing = controller.presentationGeneration

        controller.beginPresentation() // reopened during the fade-out
        panel.alphaValue = 0.4
        controller.finishDismissal(panel, generation: dismissing)

        XCTAssertTrue(panel.isVisible)
        XCTAssertEqual(panel.alphaValue, 0.4, accuracy: 0.001)
        XCTAssertTrue(QuickCaptureVisibility.shared.isCapturing)
    }

    func testCurrentDismissalHidesPanelAndClearsCapturing() {
        let controller = QuickCaptureController()
        controller.beginPresentation()
        panel.orderFront(nil)
        panel.alphaValue = 0

        controller.finishDismissal(panel, generation: controller.presentationGeneration)

        XCTAssertFalse(panel.isVisible)
        XCTAssertEqual(panel.alphaValue, 1, accuracy: 0.001)
        XCTAssertFalse(QuickCaptureVisibility.shared.isCapturing)
    }

    func testDraftIndicatorFollowsTheDraft() {
        let visibility = QuickCaptureVisibility.shared
        let controller = QuickCaptureController()
        XCTAssertFalse(visibility.hasDraft)

        controller.model.body = "  \n"
        XCTAssertFalse(visibility.hasDraft, "blank text isn't a draft")
        controller.model.title = "Call back"
        XCTAssertTrue(visibility.hasDraft)

        controller.discard()
        XCTAssertFalse(visibility.hasDraft)
    }
}
