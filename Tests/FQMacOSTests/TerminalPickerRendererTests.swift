import XCTest

@testable import FQCore
@testable import FQMacOS

final class TerminalPickerRendererTests: XCTestCase {
  private let applications = [
    rendererCandidate(
      pid: 63471,
      name: "Ghostty",
      bundleIdentifier: "com.mitchellh.ghostty",
      isActive: true
    ),
    rendererCandidate(
      pid: 8814,
      name: "微信",
      bundleIdentifier: "com.tencent.xinWeChat",
      isHidden: true
    ),
    rendererCandidate(pid: 1433, name: "Finder", bundleIdentifier: "com.apple.finder"),
  ]

  func testWidePickerUsesBtopStyleFrameColumnsActionsAndLocation() {
    let output = render(makeSession(), rows: 24, columns: 160)

    XCTAssertTrue(output.contains("┌─ fq"))
    XCTAssertFalse(output.contains("┌─ 1 fq"))
    XCTAssertTrue(
      output.contains("f 筛选 │ u 暂停 │ r 反向:关 │ ‹ 智能 › │ 实时 │ 模式 强退")
    )
    XCTAssertTrue(output.contains("PID"))
    XCTAssertTrue(output.contains("应用"))
    XCTAssertTrue(output.contains("BUNDLE ID"))
    XCTAssertTrue(output.contains("状态"))
    XCTAssertTrue(output.contains("● 活跃"))
    XCTAssertTrue(output.contains("◇ 隐藏"))
    XCTAssertTrue(output.contains("t 退出"))
    XCTAssertTrue(output.contains("K 强退"))
    XCTAssertTrue(output.contains("1/3"))

    let lines = renderedLines(output)
    XCTAssertEqual(lines.count, 24)
    XCTAssertTrue(lines.allSatisfy { TerminalText.displayWidth($0) == 159 })
  }

  func testNarrowPickerDropsBundleColumnWithoutBreakingFrameWidth() {
    let output = render(makeSession(), rows: 12, columns: 50)

    XCTAssertFalse(output.contains("BUNDLE ID"))
    XCTAssertTrue(output.contains("应用"))
    XCTAssertEqual(renderedLines(output).count, 12)
    XCTAssertTrue(renderedLines(output).allSatisfy { TerminalText.displayWidth($0) == 49 })
  }

  func testFilteringViewSurfacesModeLiveQueryAndRestoreAction() {
    var session = makeSession()
    _ = session.handle(.text("/"))
    _ = session.handle(.text("微"))

    let output = render(session, rows: 16, columns: 90)

    XCTAssertTrue(output.contains("筛选› 微█"))
    XCTAssertTrue(output.contains("↵ 应用 · esc 还原"))
    XCTAssertTrue(output.contains("输入筛选"))
    XCTAssertTrue(output.contains("微信"))
    XCTAssertFalse(output.contains("Ghostty"))
  }

  func testFilteringViewRendersCursorInsideUnicodeQuery() {
    var session = makeSession()
    _ = session.handle(.text("/"))
    _ = session.handle(.text("微"))
    _ = session.handle(.text("信"))
    _ = session.handle(.moveHorizontal(-1))

    let output = render(session, rows: 16, columns: 90)

    XCTAssertTrue(output.contains("筛选› 微█信"))
    XCTAssertEqual(session.filterCursorOffset, 1)
    XCTAssertTrue(renderedLines(output).allSatisfy { TerminalText.displayWidth($0) == 89 })
  }

  func testLongFilterScrollsHorizontallyToKeepCursorVisible() {
    var session = PickerSession(
      applications: applications,
      initialQuery: "abcdefghijklmnopqrstuvwxyz0123456789",
      defaultAction: .forceQuit
    )
    _ = session.handle(.text("f"))

    let output = render(session, rows: 12, columns: 50)
    let statusLine = renderedLines(output)[1]

    XCTAssertTrue(statusLine.contains("█"))
    XCTAssertFalse(statusLine.contains("abcdefgh"))
    XCTAssertEqual(TerminalText.displayWidth(statusLine), 49)
  }

  func testForceConfirmationStaysInsidePickerAndExplainsFinderRelaunch() {
    var session = PickerSession(
      applications: [applications[2]],
      initialQuery: "",
      defaultAction: .forceQuit
    )
    _ = session.handle(.enter)

    let output = render(session, rows: 18, columns: 90)

    XCTAssertTrue(output.contains("确认强制退出"))
    XCTAssertTrue(output.contains("强制退出"))
    XCTAssertTrue(output.contains("Finder"))
    XCTAssertTrue(output.contains("由 macOS 自动重新打开"))
    XCTAssertTrue(output.contains("y 执行"))
    XCTAssertTrue(output.contains("n/Esc 返回"))
    XCTAssertFalse(output.contains("[ 执行 ]"))
  }

  func testHelpViewDocumentsBtopStyleCommands() {
    var session = makeSession()
    _ = session.handle(.text("?"))

    let output = render(session, rows: 20, columns: 100)

    XCTAssertTrue(output.contains("导航"))
    XCTAssertTrue(output.contains("鼠标滚轮浏览 · 单击定位 · 再点标记/取消"))
    XCTAssertTrue(output.contains("标题/底栏控件可点"))
    XCTAssertTrue(output.contains("点击轨迹跳转 · 拖动滑块滚动"))
    XCTAssertTrue(output.contains("切换智能/应用/PID/状态 · r  反向"))
    XCTAssertTrue(output.contains("u  暂停/继续实时应用列表"))
    XCTAssertTrue(output.contains("f 或 /"))
    XCTAssertTrue(output.contains("Backspace/Delete  删除"))
    XCTAssertTrue(output.contains("Space  标记/取消"))
    XCTAssertTrue(output.contains("v  范围"))
    XCTAssertTrue(output.contains("a  全选可见 · i  反选可见 · x  清空全部标记"))
    XCTAssertTrue(output.contains("t  正常退出 · K  强制退出"))
    XCTAssertTrue(output.contains("确认名单可用 ↑↓ 翻阅"))
    XCTAssertTrue(output.contains("F1、? 或 H  帮助"))
    XCTAssertTrue(output.contains("Ctrl-Z  挂起，fg 返回"))
  }

  func testHelpKeepsSafetyAndExitCommandsVisibleAsHeightShrinks() {
    var session = makeSession()
    _ = session.handle(.text("?"))

    let common = render(session, rows: 16, columns: 90)
    XCTAssertTrue(common.contains("确认  y 执行 · n/Esc/Enter/Space 返回"))
    XCTAssertTrue(common.contains("q/Esc/Ctrl-C 取消"))
    XCTAssertTrue(common.contains("Ctrl-Z 挂起，fg 返回"))
    XCTAssertEqual(renderedLines(common).count, 16)

    let condensed = render(session, rows: 10, columns: 60)
    XCTAssertTrue(condensed.contains("确认  y 执行 · n/Esc/Enter/Space 返回"))
    XCTAssertTrue(condensed.contains("q/Esc/Ctrl-C 取消"))
    XCTAssertTrue(condensed.contains("Ctrl-Z 挂起，fg 返回"))
    XCTAssertEqual(renderedLines(condensed).count, 10)

    let terse = render(session, rows: 6, columns: 40)
    XCTAssertTrue(terse.contains("确认 y 执行 · n/Esc 返回"))
    XCTAssertEqual(renderedLines(terse).count, 6)

    let singleLineDimensions = TerminalDimensions(rows: 1, columns: 10)
    let singleLine = render(
      session,
      rows: singleLineDimensions.rows,
      columns: singleLineDimensions.columns
    )
    XCTAssertTrue(singleLine.contains("q/Esc"))
    XCTAssertEqual(
      TerminalPickerRenderer.mouseTarget(
        session: session,
        dimensions: singleLineDimensions,
        column: 1,
        row: 1
      ),
      .command(.escape)
    )
  }

  func testMouseHitTestingTracksVisibleRowsAfterScrolling() {
    let manyApplications = (1...20).map { index in
      rendererCandidate(pid: Int32(index), name: "App \(index)")
    }
    var session = PickerSession(
      applications: manyApplications,
      initialQuery: "",
      defaultAction: .forceQuit
    )
    _ = session.handle(.last)
    let dimensions = TerminalDimensions(rows: 10, columns: 90)

    XCTAssertEqual(
      TerminalPickerRenderer.mouseTarget(
        session: session,
        dimensions: dimensions,
        column: 10,
        row: 4
      ),
      .application(14)
    )
    XCTAssertEqual(
      TerminalPickerRenderer.mouseTarget(
        session: session,
        dimensions: dimensions,
        column: 10,
        row: 9
      ),
      .application(19)
    )
    XCTAssertNil(
      TerminalPickerRenderer.mouseTarget(
        session: session,
        dimensions: dimensions,
        column: 1,
        row: 4
      )
    )
  }

  func testLongListRendersBtopStyleScrollbarAtViewportExtremes() {
    let manyApplications = (1...20).map { index in
      rendererCandidate(pid: Int32(index), name: "App \(index)")
    }
    var session = PickerSession(
      applications: manyApplications,
      initialQuery: "",
      defaultAction: .forceQuit
    )

    var lines = renderedLines(render(session, rows: 10, columns: 90))
    XCTAssertTrue(lines[2].hasSuffix("↑│"))
    XCTAssertTrue(lines[3].hasSuffix("█│"))
    XCTAssertTrue(lines[8].hasSuffix("↓│"))
    XCTAssertTrue(lines.allSatisfy { TerminalText.displayWidth($0) == 89 })

    _ = session.handle(.last)
    lines = renderedLines(render(session, rows: 10, columns: 90))
    XCTAssertTrue(lines[2].hasSuffix("↑│"))
    XCTAssertTrue(lines[7].hasSuffix("█│"))
    XCTAssertTrue(lines[8].hasSuffix("↓│"))
    XCTAssertTrue(lines.allSatisfy { TerminalText.displayWidth($0) == 89 })
  }

  func testScrollbarMouseTargetsNavigateWithoutBecomingApplicationClicks() {
    let manyApplications = (1...20).map { index in
      rendererCandidate(pid: Int32(index), name: "App \(index)")
    }
    var session = PickerSession(
      applications: manyApplications,
      initialQuery: "",
      defaultAction: .forceQuit
    )
    let dimensions = TerminalDimensions(rows: 10, columns: 90)
    let scrollbarColumn = dimensions.columns - 2

    XCTAssertEqual(
      TerminalPickerRenderer.mouseTarget(
        session: session,
        dimensions: dimensions,
        column: scrollbarColumn,
        row: 3
      ),
      .command(.positionViewport(startIndex: 0, listRows: 6))
    )
    XCTAssertEqual(
      TerminalPickerRenderer.mouseTarget(
        session: session,
        dimensions: dimensions,
        column: scrollbarColumn,
        row: 9
      ),
      .command(.positionViewport(startIndex: 6, listRows: 6))
    )
    XCTAssertEqual(
      TerminalPickerRenderer.mouseTarget(
        session: session,
        dimensions: dimensions,
        column: scrollbarColumn,
        row: 4
      ),
      .scrollbarThumb
    )
    XCTAssertEqual(
      TerminalPickerRenderer.mouseTarget(
        session: session,
        dimensions: dimensions,
        column: scrollbarColumn,
        row: 8
      ),
      .command(.positionViewport(startIndex: 14, listRows: 6))
    )
    XCTAssertEqual(
      TerminalPickerRenderer.mouseTarget(
        session: session,
        dimensions: dimensions,
        column: scrollbarColumn - 1,
        row: 4
      ),
      .application(0)
    )

    _ = session.handle(.positionViewport(startIndex: 14, listRows: 6))
    XCTAssertEqual(session.state.selectedIndex, 14)
    XCTAssertEqual(session.visibleApplicationRange(listRows: 6), 14..<20)
    XCTAssertEqual(
      TerminalPickerRenderer.mouseTarget(
        session: session,
        dimensions: dimensions,
        column: scrollbarColumn,
        row: 8
      ),
      .scrollbarThumb
    )
  }

  func testScrollbarDragTargetsClampToTheProportionalTrack() {
    let manyApplications = (1...20).map { index in
      rendererCandidate(pid: Int32(index), name: "App \(index)")
    }
    var session = PickerSession(
      applications: manyApplications,
      initialQuery: "",
      defaultAction: .forceQuit
    )
    let dimensions = TerminalDimensions(rows: 10, columns: 90)
    session.synchronizeViewport(listRows: 6)

    XCTAssertEqual(
      TerminalPickerRenderer.scrollbarDragTarget(
        session: session,
        dimensions: dimensions,
        row: 1
      ),
      .command(.positionViewport(startIndex: 0, listRows: 6))
    )
    XCTAssertEqual(
      TerminalPickerRenderer.scrollbarDragTarget(
        session: session,
        dimensions: dimensions,
        row: 6
      ),
      .command(.positionViewport(startIndex: 7, listRows: 6))
    )
    XCTAssertEqual(
      TerminalPickerRenderer.scrollbarDragTarget(
        session: session,
        dimensions: dimensions,
        row: 10
      ),
      .command(.positionViewport(startIndex: 14, listRows: 6))
    )

    _ = session.handle(.text("H"))
    XCTAssertNil(
      TerminalPickerRenderer.scrollbarDragTarget(
        session: session,
        dimensions: dimensions,
        row: 8
      )
    )
  }

  func testFittingListDoesNotReserveAScrollbarColumn() {
    let session = makeSession()
    let dimensions = TerminalDimensions(rows: 10, columns: 90)
    let lines = renderedLines(
      render(session, rows: dimensions.rows, columns: dimensions.columns)
    )

    XCTAssertFalse(lines[2].hasSuffix("↑│"))
    XCTAssertEqual(
      TerminalPickerRenderer.mouseTarget(
        session: session,
        dimensions: dimensions,
        column: dimensions.columns - 2,
        row: 4
      ),
      .application(0)
    )
  }

  func testMouseHitTestingMapsVisibleBtopStyleControlsToKeyboardCommands() {
    let session = makeSession()
    let dimensions = TerminalDimensions(rows: 24, columns: 160)

    XCTAssertEqual(
      mouseTarget(at: "f 筛选", row: 1, session: session, dimensions: dimensions),
      .command(.text("f"))
    )
    XCTAssertEqual(
      mouseTarget(at: "u 暂停", row: 1, session: session, dimensions: dimensions),
      .command(.text("u"))
    )
    XCTAssertEqual(
      mouseTarget(at: "r 反向:关", row: 1, session: session, dimensions: dimensions),
      .command(.text("r"))
    )
    XCTAssertEqual(
      mouseTarget(at: "‹ ", row: 1, session: session, dimensions: dimensions),
      .command(.moveHorizontal(-1))
    )
    XCTAssertEqual(
      mouseTarget(at: " ›", row: 1, session: session, dimensions: dimensions),
      .command(.moveHorizontal(1))
    )
    XCTAssertEqual(
      mouseTarget(at: "筛选", row: 2, session: session, dimensions: dimensions),
      .command(.text("f"))
    )
    XCTAssertEqual(
      mouseTarget(at: "Space 标记", row: 24, session: session, dimensions: dimensions),
      .command(.text(" "))
    )
    XCTAssertEqual(
      mouseTarget(at: "v 范围", row: 24, session: session, dimensions: dimensions),
      .command(.text("v"))
    )
    XCTAssertEqual(
      mouseTarget(at: "a 全选", row: 24, session: session, dimensions: dimensions),
      .command(.text("a"))
    )
    XCTAssertEqual(
      mouseTarget(at: "i 反选", row: 24, session: session, dimensions: dimensions),
      .command(.text("i"))
    )
    XCTAssertEqual(
      mouseTarget(at: "x 清空", row: 24, session: session, dimensions: dimensions),
      .command(.text("x"))
    )
    XCTAssertEqual(
      mouseTarget(at: "↵ 操作", row: 24, session: session, dimensions: dimensions),
      .command(.enter)
    )
    XCTAssertEqual(
      mouseTarget(at: "t 退出", row: 24, session: session, dimensions: dimensions),
      .command(.text("t"))
    )
    XCTAssertEqual(
      mouseTarget(at: "K 强退", row: 24, session: session, dimensions: dimensions),
      .command(.text("K"))
    )
    XCTAssertEqual(
      mouseTarget(at: "f 筛选", row: 24, session: session, dimensions: dimensions),
      .command(.text("f"))
    )
    XCTAssertEqual(
      mouseTarget(at: "? 帮助", row: 24, session: session, dimensions: dimensions),
      .command(.help)
    )
    XCTAssertEqual(
      mouseTarget(at: "q 关闭", row: 24, session: session, dimensions: dimensions),
      .command(.text("q"))
    )
  }

  func testMouseHitTestingMapsClearResumeAndCompactControlsOnlyWhenVisible() {
    var filteredSession = PickerSession(
      applications: applications,
      initialQuery: "ghost",
      defaultAction: .forceQuit
    )
    let dimensions = TerminalDimensions(rows: 16, columns: 90)
    XCTAssertEqual(
      mouseTarget(
        at: "del 清除",
        row: 2,
        session: filteredSession,
        dimensions: dimensions
      ),
      .command(.deleteForward)
    )

    _ = filteredSession.handle(.text("u"))
    XCTAssertEqual(
      mouseTarget(
        at: "已暂停",
        row: 2,
        session: filteredSession,
        dimensions: dimensions
      ),
      .command(.text("u"))
    )

    let compactDimensions = TerminalDimensions(rows: 4, columns: 40)
    let compactSession = makeSession()
    XCTAssertEqual(
      mouseTarget(
        at: "↵",
        row: 3,
        session: compactSession,
        dimensions: compactDimensions
      ),
      .command(.enter)
    )
    XCTAssertEqual(
      mouseTarget(
        at: "q",
        row: 3,
        session: compactSession,
        dimensions: compactDimensions
      ),
      .command(.text("q"))
    )
  }

  func testHelpCanBeClosedByClickingItsFooterAtRegularAndTinySizes() {
    var session = makeSession()
    _ = session.handle(.text("?"))
    let dimensions = TerminalDimensions(rows: 18, columns: 90)

    XCTAssertEqual(
      mouseTarget(
        at: "? / H / q / esc  返回",
        row: 18,
        session: session,
        dimensions: dimensions
      ),
      .command(.escape)
    )

    let tinyDimensions = TerminalDimensions(rows: 2, columns: 10)
    let output = render(session, rows: tinyDimensions.rows, columns: tinyDimensions.columns)
    XCTAssertEqual(renderedLines(output).count, 2)
    XCTAssertEqual(
      TerminalPickerRenderer.mouseTarget(
        session: session,
        dimensions: tinyDimensions,
        column: 1,
        row: 2
      ),
      .command(.escape)
    )
  }

  func testMouseHitTestingFindsBothConfirmationCommands() {
    var session = makeSession()
    _ = session.handle(.enter)
    let dimensions = TerminalDimensions(rows: 18, columns: 90)
    var targets: [PickerMouseTarget] = []

    for row in 1...dimensions.rows {
      for column in 1..<dimensions.columns {
        if let target = TerminalPickerRenderer.mouseTarget(
          session: session,
          dimensions: dimensions,
          column: column,
          row: row
        ) {
          targets.append(target)
        }
      }
    }

    XCTAssertTrue(targets.contains(.command(.confirmExit)))
    XCTAssertTrue(targets.contains(.command(.cancelExit)))
  }

  func testMouseHitTestingExposesOnlyReturnWhenConfirmationTargetDisappears() {
    var session = makeSession()
    _ = session.handle(.enter)
    _ = session.replaceApplications([])
    let dimensions = TerminalDimensions(rows: 18, columns: 90)
    var targets: [PickerMouseTarget] = []

    for row in 1...dimensions.rows {
      for column in 1..<dimensions.columns {
        if let target = TerminalPickerRenderer.mouseTarget(
          session: session,
          dimensions: dimensions,
          column: column,
          row: row
        ) {
          targets.append(target)
        }
      }
    }

    XCTAssertFalse(targets.contains(.command(.confirmExit)))
    XCTAssertTrue(targets.contains(.command(.cancelExit)))
  }

  func testCompactConfirmationKeepsYesAndNoCommandsVisibleAndClickable() {
    var session = makeSession()
    _ = session.handle(.enter)
    let shortDimensions = TerminalDimensions(rows: 7, columns: 40)
    var output = render(
      session,
      rows: shortDimensions.rows,
      columns: shortDimensions.columns
    )

    XCTAssertTrue(output.contains("y 执行"))
    XCTAssertTrue(output.contains("n/Esc 返回"))
    XCTAssertTrue(output.contains("未保存的内容可能会丢失"))
    XCTAssertTrue(
      mouseTargets(session: session, dimensions: shortDimensions).contains(
        .command(.confirmExit)))
    XCTAssertTrue(
      mouseTargets(session: session, dimensions: shortDimensions).contains(
        .command(.cancelExit)))

    var narrowSession = makeSession()
    _ = narrowSession.handle(.enter)
    let oneLineDimensions = TerminalDimensions(rows: 1, columns: 10)
    output = render(
      narrowSession,
      rows: oneLineDimensions.rows,
      columns: oneLineDimensions.columns
    )
    XCTAssertTrue(output.contains("y/n"))
    XCTAssertTrue(
      mouseTargets(session: narrowSession, dimensions: oneLineDimensions)
        .contains(.command(.confirmExit))
    )
    XCTAssertTrue(
      mouseTargets(session: narrowSession, dimensions: oneLineDimensions)
        .contains(.command(.cancelExit))
    )
  }

  func testCompactConfirmationExposesOnlyReturnAfterTargetExits() {
    var session = makeSession()
    _ = session.handle(.enter)
    _ = session.replaceApplications([])
    let dimensions = TerminalDimensions(rows: 3, columns: 16)
    let output = render(session, rows: dimensions.rows, columns: dimensions.columns)
    let targets = mouseTargets(session: session, dimensions: dimensions)

    XCTAssertTrue(output.contains("n/Esc 返回"))
    XCTAssertFalse(targets.contains(.command(.confirmExit)))
    XCTAssertTrue(targets.contains(.command(.cancelExit)))
  }

  func testNormalQuitShortcutOpensNonDestructiveConfirmation() {
    var session = makeSession()
    _ = session.handle(.text("t"))

    let output = render(session, rows: 18, columns: 90)

    XCTAssertTrue(output.contains("正常退出"))
    XCTAssertTrue(output.contains("应用可以拒绝或显示保存提示"))
    XCTAssertTrue(output.contains("y 执行"))
    XCTAssertFalse(output.contains("[ 执行 ]"))
    XCTAssertFalse(output.contains("未保存的内容可能会丢失"))
  }

  func testBrowseTextShowsFilterHintInsteadOfChangingQuery() {
    var session = makeSession()
    _ = session.handle(.text("c"))

    let output = render(session, rows: 16, columns: 90)

    XCTAssertTrue(output.contains("提示  筛选请先按 f 或 /"))
    XCTAssertTrue(output.contains("f / 筛选"))
    XCTAssertEqual(session.state.query, "")
  }

  func testBrowsePasteShowsAnExplicitFilterHint() {
    var session = makeSession()
    _ = session.handle(.paste("typora"))

    let output = render(session, rows: 16, columns: 90)

    XCTAssertTrue(output.contains("提示  粘贴筛选请先按 f 或 /"))
    XCTAssertEqual(session.state.query, "")
  }

  func testBrowseFooterExplainsVimMarkingAndActionsWithoutEllipses() {
    let output = render(makeSession(), rows: 16, columns: 160)
    let footer = try! XCTUnwrap(renderedLines(output).last)

    XCTAssertTrue(footer.contains("jk 移动"))
    XCTAssertTrue(footer.contains("Space 标记"))
    XCTAssertTrue(footer.contains("v 范围"))
    XCTAssertTrue(footer.contains("a 全选"))
    XCTAssertTrue(footer.contains("i 反选"))
    XCTAssertTrue(footer.contains("x 清空"))
    XCTAssertTrue(footer.contains("↵ 操作"))
    XCTAssertTrue(footer.contains("t 退出"))
    XCTAssertTrue(footer.contains("K 强退"))
    XCTAssertFalse(footer.contains("…"))
  }

  func testMarkedRowsAndBatchCountStayVisible() {
    var session = makeSession()
    _ = session.handle(.text(" "))
    _ = session.handle(.text("j"))
    _ = session.handle(.text(" "))

    let output = render(session, rows: 16, columns: 100)

    XCTAssertTrue(output.contains(" ✓"))
    XCTAssertTrue(output.contains("›✓"))
    XCTAssertTrue(output.contains("已选 2 · 2/3"))
  }

  func testBatchConfirmationNamesTheActionTargetsAndSkippedCount() {
    var session = makeSession()
    _ = session.handle(.text(" "))
    _ = session.handle(.text("j"))
    _ = session.handle(.text(" "))
    _ = session.handle(.text("u"))
    _ = session.replaceApplications(Array(applications.dropFirst()))
    _ = session.handle(.text("K"))

    let output = render(session, rows: 16, columns: 90)

    XCTAssertTrue(output.contains("确认强制退出 ×2"))
    XCTAssertTrue(output.contains("1/2 可用"))
    XCTAssertTrue(output.contains("只会处理剩余 1 个"))
  }

  func testConfirmationShowsExactlyThePlannedTargetsAcrossFilters() {
    var session = makeSession()
    _ = session.handle(.text(" "))
    _ = session.handle(.text("j"))
    _ = session.handle(.text(" "))
    _ = session.handle(.text("f"))
    _ = session.handle(.text("Finder"))
    _ = session.handle(.enter)
    _ = session.handle(.text("t"))

    let output = render(session, rows: 16, columns: 100)

    XCTAssertTrue(output.contains("PID"))
    XCTAssertTrue(output.contains("Ghostty"))
    XCTAssertTrue(output.contains("微信"))
    XCTAssertFalse(output.contains("Finder"))
    XCTAssertEqual(session.confirmationPlan?.applications, Array(applications.prefix(2)))
    XCTAssertTrue(output.contains("确认正常退出"))
    XCTAssertTrue(output.contains("y 执行"))
    XCTAssertTrue(output.contains("n/Esc 返回"))
    XCTAssertFalse(output.contains("[ 执行 ]"))
    XCTAssertFalse(output.contains("[ 取消 ]"))
    XCTAssertFalse(output.contains("←→/Tab"))
    _ = session.handle(.text("n"))
    XCTAssertEqual(session.state.selectedApplication, applications[2])
  }

  func testConfirmationListsAndLabelsTargetsEvenWithNoMatchingBrowseRows() {
    var session = makeSession()
    _ = session.handle(.text("a"))
    _ = session.handle(.text("f"))
    _ = session.handle(.text("no match"))
    _ = session.handle(.enter)
    _ = session.handle(.enter)
    _ = session.replaceApplications(Array(applications.dropFirst()))
    let rows = renderedLines(render(session, rows: 10, columns: 90))
    XCTAssertTrue(rows[3].contains("Ghostty"))
    XCTAssertTrue(rows[3].contains("×"))
    XCTAssertTrue(rows[3].contains("已退出"))
    XCTAssertTrue(rows[4].contains("✓"))
    XCTAssertFalse(rows.joined().contains("没有匹配"))
    XCTAssertEqual(
      session.handle(.confirmExit),
      .select(
        ApplicationExitPlan(applications: Array(applications.dropFirst()), action: .forceQuit)))
  }

  func testSmallWindowsKeepTheFilterCursorAndTheActualConfirmationTarget() {
    var session = makeSession()
    let narrow = render(session, rows: 12, columns: 40)
    for hint in ["f 筛选", "↵ 确认", "? 帮助"] { XCTAssertTrue(narrow.contains(hint), hint) }
    _ = session.handle(.text("f"))
    _ = session.handle(.text("微信"))
    _ = session.handle(.moveHorizontal(-1))
    for (rows, columns) in [(5, 80), (2, 18), (1, 12)] {
      XCTAssertTrue(render(session, rows: rows, columns: columns).contains("微█信"))
    }
    _ = session.handle(.enter)
    _ = session.handle(.enter)
    for size in [(5, 80), (3, 18), (2, 18), (1, 20)] {
      let lines = renderedLines(render(session, rows: size.0, columns: size.1))
      XCTAssertTrue(lines.joined().contains("微信"))
      XCTAssertTrue(lines.allSatisfy { TerminalText.displayWidth($0) == size.1 - 1 })
    }
  }

  func testConfirmationMouseActionsOnlyOccupyTheirRenderedCommandCells() {
    var session = PickerSession(
      applications: [rendererCandidate(pid: 1, name: "y/n 执行")], initialQuery: "",
      defaultAction: .forceQuit)
    _ = session.handle(.enter)
    for size in [(12, 25), (12, 21), (12, 40), (5, 80), (3, 14), (1, 10)] {
      let dimensions = TerminalDimensions(rows: size.0, columns: size.1)
      let lines = renderedLines(render(session, rows: size.0, columns: size.1))
      let footer = lines[size.0 - 1]
      for (key, event) in [("y", PickerEvent.confirmExit), ("n", .cancelExit)] {
        let index = footer.range(of: key, options: .backwards)!.lowerBound
        let column = TerminalText.displayWidth(String(footer[..<index])) + 1
        XCTAssertEqual(
          TerminalPickerRenderer.mouseTarget(
            session: session, dimensions: dimensions, column: column, row: size.0), .command(event),
          "\(size) \(key)")
      }
      if let index = lines.firstIndex(where: { $0.contains("y/n 执行") }) {
        XCTAssertNil(
          mouseTarget(at: "y/n 执行", row: index + 1, session: session, dimensions: dimensions))
      }
    }
  }

  func testCommandTextAndWarningsUseTheTerminalForeground() {
    var session = makeSession()
    _ = session.handle(.enter)
    let dimensions = TerminalDimensions(rows: 12, columns: 80)
    let colored = TerminalPickerRenderer.render(
      session: session, dimensions: dimensions, colorEnabled: true, clearScreen: true)
    let withoutDecorativeColor = colored.replacingOccurrences(
      of: "\u{001B}\\[38;5;71m[┌┐└┘─│]+\u{001B}\\[0m", with: "", options: .regularExpression)
    XCTAssertTrue(colored.contains("\u{001B}[38;5;71m"))
    XCTAssertFalse(withoutDecorativeColor.contains("\u{001B}[38;5;71m"))
    XCTAssertFalse(colored.contains(";33m"))
    XCTAssertTrue(colored.contains("\u{001B}[1m ! 未保存的内容可能会丢失"))
    XCTAssertFalse(render(session, rows: 12, columns: 80).contains("\u{001B}[1m"))
  }

  func testRangeSelectionModeAndBulkCommandsAreDiscoverable() {
    var session = makeSession()
    _ = session.handle(.text("v"))

    let browse = render(session, rows: 16, columns: 100)
    XCTAssertTrue(browse.contains("范围选择"))
    XCTAssertTrue(browse.contains("v 完成"))
    XCTAssertTrue(browse.contains("esc 撤销"))

    _ = session.handle(.text("v"))
    _ = session.handle(.text("H"))
    let help = render(session, rows: 20, columns: 100)
    XCTAssertTrue(help.contains("v  范围"))
    XCTAssertTrue(help.contains("a  全选"))
    XCTAssertTrue(help.contains("i  反选"))
    XCTAssertTrue(help.contains("x  清空"))
  }

  func testRangeFooterCommandsRemainClickable() {
    var session = makeSession()
    _ = session.handle(.text("v"))
    let dimensions = TerminalDimensions(rows: 24, columns: 160)

    XCTAssertEqual(
      mouseTarget(at: "v/Space 完成", row: 24, session: session, dimensions: dimensions),
      .command(.text("v"))
    )
    XCTAssertEqual(
      mouseTarget(at: "Space", row: 24, session: session, dimensions: dimensions),
      .command(.text(" "))
    )
    XCTAssertEqual(
      mouseTarget(at: "esc 撤销", row: 24, session: session, dimensions: dimensions),
      .command(.escape)
    )
    XCTAssertEqual(
      mouseTarget(at: "↵", row: 24, session: session, dimensions: dimensions),
      .command(.enter)
    )
  }

  func testBrowseHeaderReflectsSortFieldAndReverseState() {
    var session = makeSession()

    _ = session.handle(.moveHorizontal(1))
    var output = render(session, rows: 16, columns: 90)
    XCTAssertTrue(output.contains("‹ 应用 ›"))
    XCTAssertTrue(output.contains("r 反向:关"))

    _ = session.handle(.text("r"))
    output = render(session, rows: 16, columns: 90)
    XCTAssertTrue(output.contains("‹ 应用 ›"))
    XCTAssertTrue(output.contains("r 反向:开"))
  }

  func testPausedListMakesFrozenStateAndResumeActionVisible() {
    var session = makeSession()
    _ = session.handle(.text("u"))

    let output = render(session, rows: 16, columns: 100)

    XCTAssertTrue(output.contains("u 继续"))
    XCTAssertTrue(output.contains("已暂停 │ 模式 强退"))
    XCTAssertTrue(output.contains("已暂停 · 3 个应用"))
  }

  func testActionOnEmptyFilterExplainsWhyNothingOpened() {
    var session = PickerSession(
      applications: applications,
      initialQuery: "does-not-match",
      defaultAction: .forceQuit
    )

    XCTAssertEqual(session.handle(.enter), .stay(redraw: true))
    let output = render(session, rows: 16, columns: 90)

    XCTAssertEqual(session.phase, .browse)
    XCTAssertTrue(output.contains("提示  当前筛选没有匹配"))
    XCTAssertTrue(output.contains("0/0"))
  }

  func testConfirmationDisablesActionWhenRefreshedTargetHasExited() {
    var session = PickerSession(
      applications: applications,
      initialQuery: "",
      defaultAction: .forceQuit
    )
    _ = session.handle(.enter)
    _ = session.replaceApplications(Array(applications.dropFirst()))

    let output = render(session, rows: 18, columns: 90)

    XCTAssertTrue(output.contains("目标应用已经退出或不再可用"))
    XCTAssertTrue(output.contains("fq 不会发送退出请求"))
    XCTAssertTrue(output.contains("n/Esc 返回"))
    XCTAssertFalse(output.contains("y 执行"))
  }

  private func makeSession() -> PickerSession {
    PickerSession(
      applications: applications,
      initialQuery: "",
      defaultAction: .forceQuit
    )
  }

  private func render(
    _ session: PickerSession,
    rows: Int,
    columns: Int
  ) -> String {
    TerminalPickerRenderer.render(
      session: session,
      dimensions: TerminalDimensions(rows: rows, columns: columns),
      colorEnabled: false,
      clearScreen: true
    )
  }

  private func renderedLines(_ output: String) -> [String] {
    let prefix = "\u{001B}[H\u{001B}[2J"
    return output.replacingOccurrences(of: prefix, with: "")
      .components(separatedBy: "\r\n")
  }

  private func mouseTarget(
    at label: String,
    row: Int,
    session: PickerSession,
    dimensions: TerminalDimensions
  ) -> PickerMouseTarget? {
    let output = render(session, rows: dimensions.rows, columns: dimensions.columns)
    let line = renderedLines(output)[row - 1]
    guard let range = line.range(of: label) else {
      XCTFail("Expected rendered row \(row) to contain \(label)")
      return nil
    }
    let column = TerminalText.displayWidth(String(line[..<range.lowerBound])) + 1
    return TerminalPickerRenderer.mouseTarget(
      session: session,
      dimensions: dimensions,
      column: column,
      row: row
    )
  }

  private func mouseTargets(
    session: PickerSession,
    dimensions: TerminalDimensions
  ) -> [PickerMouseTarget] {
    var targets: [PickerMouseTarget] = []
    for row in 1...dimensions.rows {
      for column in 1..<dimensions.columns {
        if let target = TerminalPickerRenderer.mouseTarget(
          session: session,
          dimensions: dimensions,
          column: column,
          row: row
        ) {
          targets.append(target)
        }
      }
    }
    return targets
  }
}

private func rendererCandidate(
  pid: Int32,
  name: String,
  bundleIdentifier: String? = nil,
  isActive: Bool = false,
  isHidden: Bool = false
) -> ApplicationCandidate {
  ApplicationCandidate(
    id: ApplicationIdentity(
      processIdentifier: pid,
      bundleIdentifier: bundleIdentifier,
      launchDate: nil
    ),
    name: name,
    isActive: isActive,
    isHidden: isHidden
  )
}
