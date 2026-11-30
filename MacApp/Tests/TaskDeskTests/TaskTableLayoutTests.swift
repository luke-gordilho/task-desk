import SwiftUI
import TaskCore
import Testing
@testable import TaskDesk

@MainActor @Test func taskTitleWidthSurvivesRebuildingTheTable() throws {
    let suite = "TaskDeskWidths-" + UUID().uuidString
    let prefs = try #require(UserDefaults(suiteName: suite))
    let dir = FileManager.default.temporaryDirectory.appendingPathComponent(suite)
    defer {
        prefs.removePersistentDomain(forName: suite)
        try? FileManager.default.removeItem(at: dir)
    }
    let desk = Desk(defaults: prefs, store: try TaskStore(url: dir.appendingPathComponent("fixture.db")))
    func findTable(_ view: NSView) -> NSTableView? {
        if let table = view as? NSTableView { return table }
        for child in view.subviews {
            if let table = findTable(child) { return table }
        }
        return nil
    }
    func mounted() throws -> (NSWindow, NSTableView) {
        let root = WorkspaceView().environmentObject(desk).defaultAppStorage(prefs)
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 1130, height: 900), styleMask: [.titled,.resizable], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        let host = NSHostingView(rootView: root)
        window.contentView = host
        host.layoutSubtreeIfNeeded()
        RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.3))
        return (window, try #require(findTable(host)))
    }
    let (firstWindow, first) = try mounted()
    let column = try #require(first.tableColumns.first)
    #expect(column.width == 574)
    let desired = column.width + 63
    column.width = desired
    RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.5))
    firstWindow.contentView = nil
    firstWindow.close()
    let (secondWindow, second) = try mounted()
    defer { secondWindow.close() }
    #expect(second.tableColumns.first?.width == desired)
}
