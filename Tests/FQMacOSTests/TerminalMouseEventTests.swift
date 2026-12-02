import XCTest

@testable import FQCore
@testable import FQMacOS

final class TerminalMouseEventTests: XCTestCase {
  func testParsesLeftClickDragReleaseAndWheelEventsFromSGRPayloads() {
    XCTAssertEqual(
      TerminalMouseEvent.parse(sgrPayload: "0;12;4", terminator: "M"),
      TerminalMouseEvent(action: .leftPress, column: 12, row: 4)
    )
    XCTAssertEqual(
      TerminalMouseEvent.parse(sgrPayload: "32;12;5", terminator: "M"),
      TerminalMouseEvent(action: .leftDrag, column: 12, row: 5)
    )
    XCTAssertEqual(
      TerminalMouseEvent.parse(sgrPayload: "0;12;5", terminator: "m"),
      TerminalMouseEvent(action: .leftRelease, column: 12, row: 5)
    )
    XCTAssertEqual(
      TerminalMouseEvent.parse(sgrPayload: "64;8;9", terminator: "M"),
      TerminalMouseEvent(action: .scrollUp, column: 8, row: 9)
    )
    XCTAssertEqual(
      TerminalMouseEvent.parse(sgrPayload: "65;8;9", terminator: "M"),
      TerminalMouseEvent(action: .scrollDown, column: 8, row: 9)
    )
  }

  func testRejectsUnsupportedButtonsAndMalformedMouseEvents() {
    XCTAssertNil(TerminalMouseEvent.parse(sgrPayload: "32;12;4", terminator: "m"))
    XCTAssertNil(TerminalMouseEvent.parse(sgrPayload: "1;12;4", terminator: "M"))
    XCTAssertNil(TerminalMouseEvent.parse(sgrPayload: "1;12;4", terminator: "m"))
    XCTAssertNil(TerminalMouseEvent.parse(sgrPayload: "66;12;4", terminator: "M"))
    XCTAssertNil(TerminalMouseEvent.parse(sgrPayload: "128;12;4", terminator: "M"))
    XCTAssertNil(TerminalMouseEvent.parse(sgrPayload: "0;0;4", terminator: "M"))
    XCTAssertNil(TerminalMouseEvent.parse(sgrPayload: "not-mouse", terminator: "M"))
    XCTAssertNil(TerminalMouseEvent.parse(sgrPayload: "0;12;4", terminator: "X"))
  }

  func testScrollbarDragStartsOnlyOnThumbAndStopsOnRelease() {
    let applications = (1...20).map { index in
      mouseCandidate(pid: Int32(index), name: "App \(index)")
    }
    var session = PickerSession(
      applications: applications,
      initialQuery: "",
      defaultAction: .forceQuit
    )
    session.synchronizeViewport(listRows: 6)
    let dimensions = TerminalDimensions(rows: 10, columns: 90)
    var interaction = TerminalMouseInteraction()

    XCTAssertNil(
      interaction.event(
        for: TerminalMouseEvent(action: .leftDrag, column: 88, row: 8),
        session: session,
        dimensions: dimensions
      )
    )
    XCTAssertFalse(interaction.isDraggingScrollbar)

    XCTAssertNil(
      interaction.event(
        for: TerminalMouseEvent(action: .leftPress, column: 88, row: 4),
        session: session,
        dimensions: dimensions
      )
    )
    XCTAssertTrue(interaction.isDraggingScrollbar)

    let dragEvent = interaction.event(
      for: TerminalMouseEvent(action: .leftDrag, column: 40, row: 8),
      session: session,
      dimensions: dimensions
    )
    XCTAssertEqual(dragEvent, .positionViewport(startIndex: 14, listRows: 6))
    if let dragEvent {
      _ = session.handle(dragEvent)
    }
    XCTAssertEqual(session.state.selectedIndex, 14)
    XCTAssertEqual(session.visibleApplicationRange(listRows: 6), 14..<20)

    XCTAssertNil(
      interaction.event(
        for: TerminalMouseEvent(action: .leftRelease, column: 40, row: 8),
        session: session,
        dimensions: dimensions
      )
    )
    XCTAssertFalse(interaction.isDraggingScrollbar)
    XCTAssertNil(
      interaction.event(
        for: TerminalMouseEvent(action: .leftDrag, column: 88, row: 4),
        session: session,
        dimensions: dimensions
      )
    )

    XCTAssertEqual(
      interaction.event(
        for: TerminalMouseEvent(action: .leftPress, column: 88, row: 4),
        session: session,
        dimensions: dimensions
      ),
      .positionViewport(startIndex: 0, listRows: 6)
    )
    XCTAssertFalse(interaction.isDraggingScrollbar)
    XCTAssertNil(
      interaction.event(
        for: TerminalMouseEvent(action: .leftDrag, column: 88, row: 6),
        session: session,
        dimensions: dimensions
      )
    )
  }

  func testMouseWheelMovesTheViewportAndKeepsTheSelectedScreenRow() {
    let applications = (1...20).map { index in
      mouseCandidate(pid: Int32(index), name: "App \(index)")
    }
    var session = PickerSession(
      applications: applications,
      initialQuery: "",
      defaultAction: .forceQuit
    )
    session.synchronizeViewport(listRows: 6)
    _ = session.handle(.move(5))
    var interaction = TerminalMouseInteraction()
    let dimensions = TerminalDimensions(rows: 10, columns: 90)

    let scrollDown = interaction.event(
      for: TerminalMouseEvent(action: .scrollDown, column: 40, row: 6),
      session: session,
      dimensions: dimensions
    )
    XCTAssertEqual(scrollDown, .positionViewport(startIndex: 3, listRows: 6))
    if let scrollDown {
      _ = session.handle(scrollDown)
    }
    XCTAssertEqual(session.state.selectedIndex, 8)
    XCTAssertEqual(session.visibleApplicationRange(listRows: 6), 3..<9)

    let scrollUp = interaction.event(
      for: TerminalMouseEvent(action: .scrollUp, column: 40, row: 6),
      session: session,
      dimensions: dimensions
    )
    XCTAssertEqual(scrollUp, .positionViewport(startIndex: 0, listRows: 6))
    if let scrollUp {
      _ = session.handle(scrollUp)
    }
    XCTAssertEqual(session.state.selectedIndex, 5)
    XCTAssertEqual(session.visibleApplicationRange(listRows: 6), 0..<6)
  }

  func testClickingTheCurrentRowTogglesItsMarkInsteadOfOpeningAnAction() {
    let applications = (1...3).map { index in
      mouseCandidate(pid: Int32(index), name: "App \(index)")
    }
    var session = PickerSession(
      applications: applications,
      initialQuery: "",
      defaultAction: .forceQuit
    )
    var interaction = TerminalMouseInteraction()
    let dimensions = TerminalDimensions(rows: 10, columns: 90)

    let markCurrent = interaction.event(
      for: TerminalMouseEvent(action: .leftPress, column: 10, row: 4),
      session: session,
      dimensions: dimensions
    )
    XCTAssertEqual(markCurrent, .text(" "))
    if let markCurrent {
      _ = session.handle(markCurrent)
    }
    XCTAssertEqual(session.markedApplicationIdentities, [applications[0].id])
    XCTAssertEqual(session.phase, .browse)

    let moveToSecond = interaction.event(
      for: TerminalMouseEvent(action: .leftPress, column: 10, row: 5),
      session: session,
      dimensions: dimensions
    )
    XCTAssertEqual(moveToSecond, .move(1))
  }

  func testFilterClicksApplyRestoreAndClearAtTheDisplayedLabels() throws {
    let apps = [mouseCandidate(pid: 1, name: "Safari"), mouseCandidate(pid: 2, name: "Preview")]
    for dimensions in [
      TerminalDimensions(rows: 16, columns: 100), TerminalDimensions(rows: 5, columns: 80),
    ] {
      for (label, expected) in [
        ("↵ 应用", PickerEvent.enter), ("esc 还原", .escape), ("^U 清空", .clear),
      ] {
        var session = PickerSession(
          applications: apps, initialQuery: "Safari", defaultAction: .quit)
        _ = session.handle(.text("f"))
        _ = session.handle(.clear)
        _ = session.handle(.text("Preview"))
        let output = TerminalPickerRenderer.render(
          session: session, dimensions: dimensions, colorEnabled: false, clearScreen: false)
        let lines = output.components(separatedBy: "\r\n")
        let index = try XCTUnwrap(lines.lastIndex(where: { $0.contains(label) }))
        let range = try XCTUnwrap(lines[index].range(of: label))
        let column = TerminalText.displayWidth(String(lines[index][..<range.upperBound]))
        var mouse = TerminalMouseInteraction()
        let event = try XCTUnwrap(
          mouse.event(
            for: TerminalMouseEvent(action: .leftPress, column: column, row: index + 1),
            session: session, dimensions: dimensions))
        XCTAssertEqual(event, expected)
        _ = session.handle(event)
        switch expected {
        case .enter:
          XCTAssertEqual(session.phase, .browse)
          XCTAssertEqual(session.state.query, "Preview")
        case .escape:
          XCTAssertEqual(session.phase, .browse)
          XCTAssertEqual(session.state.query, "Safari")
        default:
          XCTAssertEqual(session.filterCursorOffset, 0)
          XCTAssertEqual(session.state.query, "")
        }
      }
    }
  }

  func testWheelScrollsOnlyTheConfirmationList() throws {
    let apps = (1...12).map { mouseCandidate(pid: Int32($0), name: "App \($0)") }
    var session = PickerSession(applications: apps, initialQuery: "", defaultAction: .forceQuit)
    let dimensions = TerminalDimensions(rows: 6, columns: 80)
    session.synchronizeViewport(listRows: 2)
    _ = session.handle(.text("a"))
    _ = session.handle(.enter)
    var mouse = TerminalMouseInteraction()
    let event = try XCTUnwrap(
      mouse.event(
        for: TerminalMouseEvent(action: .scrollDown, column: 8, row: 4), session: session,
        dimensions: dimensions))
    _ = session.handle(event)
    XCTAssertEqual(session.visibleApplicationRange(listRows: 2), 3..<5)
    XCTAssertEqual(session.state.selectedIndex, 0)
    XCTAssertEqual(session.confirmationPlan?.applications, apps)
  }
}

private func mouseCandidate(pid: Int32, name: String) -> ApplicationCandidate {
  ApplicationCandidate(
    id: ApplicationIdentity(
      processIdentifier: pid,
      bundleIdentifier: "example.\(pid)",
      launchDate: nil
    ),
    name: name
  )
}
