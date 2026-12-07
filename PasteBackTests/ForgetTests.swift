import AppKit
import Foundation
import Testing
@testable import PasteBack

@MainActor
struct ForgetPolicyTests {
    let boot1 = Date(timeIntervalSince1970: 1_000)
    let boot2 = Date(timeIntervalSince1970: 9_000)

    @Test func defaultsToForgettingOnShutdown() {
        #expect(ForgetWhen.default == .shutdown)
    }

    /// The Mac restarted (or lost power) since PasteBack last ran.
    @Test func forgetsAtLaunchAfterARestart() {
        #expect(ForgetWhen.shutdown.shouldForgetAtLaunch(lastBoot: boot1, currentBoot: boot2))
    }

    @Test func keepsHistoryWhenOnlyPasteBackWasRestarted() {
        #expect(!ForgetWhen.shutdown.shouldForgetAtLaunch(lastBoot: boot1, currentBoot: boot1))
    }

    /// The first launch ever has nothing to compare against.
    @Test func keepsHistoryOnTheFirstLaunch() {
        #expect(!ForgetWhen.shutdown.shouldForgetAtLaunch(lastBoot: nil, currentBoot: boot2))
    }

    /// Covers a crash or force quit, where PasteBack had no chance to forget.
    @Test func forgetOnQuitAlsoForgetsAtLaunch() {
        #expect(ForgetWhen.quit.shouldForgetAtLaunch(lastBoot: boot1, currentBoot: boot1))
    }

    @Test func neverMeansNever() {
        #expect(!ForgetWhen.never.shouldForgetAtLaunch(lastBoot: boot1, currentBoot: boot2))
    }

    @Test func quittingAlsoCountsWhenForgettingOnShutdown() {
        // Shutting down quits PasteBack; that path is handled by the power-off
        // notification, not by quitting normally.
        #expect(!ForgetWhen.shutdown.forgetsOnQuit)
        #expect(ForgetWhen.quit.forgetsOnQuit)
    }

    @Test func maximumAges() {
        #expect(MaxAge.never.interval == nil)
        #expect(MaxAge.day.interval == 86_400)
        let day: TimeInterval = 86_400
        #expect(MaxAge.week.interval == 7 * day)
        #expect(MaxAge.month.interval == 30 * day)
    }

    @Test func bootTimeIsInThePast() {
        let boot = BootTime.current()
        #expect(boot != nil)
        #expect((boot ?? .distantFuture) < .now)
    }
}

@MainActor
struct HistoryForgetTests {
    let store: HistoryStore

    init() throws {
        store = HistoryStore(container: try HistoryStore.makeContainer(inMemory: true), limit: 10)
    }

    @Test func forgettingKeepsPinnedItemsByDefault() throws {
        store.add("pinned")
        store.togglePin(try #require(store.items.first))
        store.add("normal")

        store.forgetAll(includingPinned: false)

        #expect(store.items.map(\.text) == ["pinned"])
    }

    @Test func forgettingCanIncludePinnedItems() throws {
        store.add("pinned")
        store.togglePin(try #require(store.items.first))

        store.forgetAll(includingPinned: true)

        #expect(store.items.isEmpty)
    }

    /// Unlike Clear History, automatic forgetting leaves the clipboard alone.
    @Test func forgettingDoesNotTouchTheClipboard() {
        let pasteboard = NSPasteboard.withUniqueName()
        pasteboard.clearContents()
        pasteboard.setString("still here", forType: .string)
        store.add("item")

        store.forgetAll(includingPinned: false)

        #expect(pasteboard.string(forType: .string) == "still here")
    }

    @Test func removesOnlyItemsOlderThanTheCutoff() throws {
        store.add("old")
        try #require(store.items.first).copiedAt = .now.addingTimeInterval(-3 * 86_400)
        store.add("new")

        store.forget(olderThan: .now.addingTimeInterval(-86_400), includingPinned: false)

        #expect(store.items.map(\.text) == ["new"])
    }

    @Test func ageCutoffKeepsOldPinnedItems() throws {
        store.add("old pinned")
        let item = try #require(store.items.first)
        item.copiedAt = .now.addingTimeInterval(-3 * 86_400)
        store.togglePin(item)

        store.forget(olderThan: .now.addingTimeInterval(-86_400), includingPinned: false)

        #expect(store.items.map(\.text) == ["old pinned"])
    }
}
