import CoreGraphics
import Testing
@testable import PasteBack

@MainActor
final class PasterTests {
    var trusted = true
    var promptCount = 0
    var posted = 0
    var scheduledDelay: Double?

    lazy var paster = Paster(system: .init(
        isTrusted: { [unowned self] prompt in
            if prompt { promptCount += 1 }
            return trusted
        },
        postCommandV: { [unowned self] in posted += 1 },
        after: { [unowned self] delay, work in
            scheduledDelay = delay
            work() // run right away in tests
        }
    ))

    @Test func pastesWithCommandVWhenAllowed() {
        let outcome = paster.paste()

        #expect(outcome == .pasted)
        #expect(posted == 1)
        #expect(promptCount == 0)
    }

    /// The panel has to be gone, and the app underneath focused again, before
    /// the keystroke is sent, or it would land in PasteBack.
    @Test func waitsBrieflyBeforeSendingTheKeystroke() {
        paster.paste()

        #expect((scheduledDelay ?? 0) > 0)
    }

    @Test func asksForAccessibilityPermissionInsteadOfPastingWhenNotAllowed() {
        trusted = false

        let outcome = paster.paste()

        #expect(outcome == .needsPermission)
        #expect(posted == 0)
        #expect(promptCount == 1)
    }

    @Test func asksForPermissionOnlyOncePerLaunch() {
        trusted = false

        paster.paste()
        paster.paste()

        #expect(promptCount == 1)
    }
}

struct PasteKeyTests {
    @Test func findsVOnAQwertyLayout() {
        let qwerty: [UInt16: String] = [0: "a", 8: "c", 9: "v", 11: "b"]

        #expect(PasteKey.keyCode(for: "v", translate: { qwerty[$0] }) == 9)
    }

    /// On Dvorak the V is on a different key, so a fixed key code would paste
    /// the wrong thing (Cmd+. instead of Cmd+V).
    @Test func findsVOnADvorakLayout() {
        let dvorak: [UInt16: String] = [9: ".", 47: "v"]

        #expect(PasteKey.keyCode(for: "v", translate: { dvorak[$0] }) == 47)
    }

    @Test func fallsBackToTheUSKeyWhenTheLayoutHasNoV() {
        #expect(PasteKey.keyCode(for: "v", translate: { _ in "ж" }) == 9)
    }
}
