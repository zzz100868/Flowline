import Foundation

// Command Line Tools do not ship XCTest. These assertions let the same behavioral
// cases run against the actual compiled Flowline module without an Xcode install.
@MainActor func XCTAssertEqual<T: Equatable>(_ lhs: T, _ rhs: T, _ message: String = "", file: StaticString = #file, line: UInt = #line) {
    precondition(lhs == rhs, "Expected \(lhs) == \(rhs). \(message)", file: file, line: line)
}
@MainActor func XCTAssertEqual(_ lhs: Double, _ rhs: Double, accuracy: Double, _ message: String = "") {
    precondition(abs(lhs - rhs) <= accuracy, message)
}
@MainActor func XCTAssertTrue(_ value: Bool, _ message: String = "") { precondition(value, message) }
@MainActor func XCTAssertFalse(_ value: Bool, _ message: String = "") { precondition(!value, message) }
@MainActor func XCTAssertNil<T>(_ value: T?, _ message: String = "") { precondition(value == nil, message) }
@MainActor func XCTAssertNotNil<T>(_ value: T?, _ message: String = "") { precondition(value != nil, message) }
enum AcceptanceError: Error { case missingValue(String) }
@MainActor func XCTUnwrap<T>(_ value: T?, file: StaticString = #file, line: UInt = #line) throws -> T {
    guard let value else { throw AcceptanceError.missingValue("\(file):\(line)") }
    return value
}

@main struct AcceptanceRunner {
    @MainActor static func main() async throws {
        setbuf(stdout, nil)
        let tests = FlowlineTests()
        try await tests.testManualEntryPersistsAndRejectsInvalidOrOverlappingRanges()
        print("PASS: manual entry persistence, validation, overlap and active timer isolation")
        try await tests.testCrossOneAMSplitAndHistoricalDeletion()
        print("PASS: cross-01:00 accounting, historical editing and deletion")
        try await tests.testSubjectRenameColorAndDeletionPropagateWithoutChangingTodoGroups()
        print("PASS: subject identity, rename/color propagation, deletion fallback and independent Todos")
        try await tests.testRunningPausedSleepAndGroupChangesSurviveRestart()
        print("PASS: running/paused timers, eight-hour standby, group changes and restart recovery")
        try await tests.testSaveFailureDoesNotPretendManualEntryWasSaved()
        print("PASS: failed writes return an error and roll back manual entries")
        if try await tests.testActualButtonsOpenManualEntryAndSubjectManagement() {
            print("PASS: actual UI buttons open the manual-entry and subject-management sheets")
        } else {
            print("SKIP: this command-line host does not expose SwiftUI accessibility children; interactive button testing is not certified")
        }
        try await tests.testProductionSnapshotRoundTripAndRendering()
        print("PASS: production snapshot round-trip and requested QA renders")
    }
}
