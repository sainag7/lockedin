import Foundation
import Testing
@testable import LockedIn

/// The pieces behind the Control Center button and the Lock Screen buttons.
struct OutsideAppTests {
    @Test func nextSoundVisitsEverySoundAndWraps() {
        var sound = BackgroundSound.none
        var seen: [BackgroundSound] = []
        for _ in BackgroundSound.allCases {
            seen.append(sound)
            sound = sound.next
        }
        #expect(Set(seen) == Set(BackgroundSound.allCases))
        #expect(sound == .none)
    }

    @Test func targetLengths() {
        #expect(TargetLength.appDefault.minutes == nil)
        #expect(TargetLength.none.minutes == 0)
        #expect(TargetLength.min50.minutes == 50)
        #expect(TargetLength.min120.minutes == 120)
        #expect(TargetLength.none.shortLabel == nil)
        #expect(TargetLength.min90.shortLabel == "90m")
    }

    @Test func everySoundAndTargetHasADisplayName() {
        for sound in BackgroundSound.allCases {
            #expect(BackgroundSound.caseDisplayRepresentations[sound] != nil, "\(sound) has no name in Shortcuts")
        }
        for target in TargetLength.allCases {
            #expect(TargetLength.caseDisplayRepresentations[target] != nil, "\(target) has no name in Shortcuts")
        }
    }

    @Test func controlCenterRefreshesWhenASessionStartsOrEnds() {
        let h = Harness()
        let engine = h.makeEngine()
        var refreshes = 0
        engine.onSessionStartOrEnd = { refreshes += 1 }

        engine.start(subjectID: nil, targetSeconds: nil, at: t0)
        #expect(refreshes == 1)
        engine.pause(at: t0 + minute)
        engine.resume(at: t0 + 2 * minute)
        #expect(refreshes == 1, "pausing doesn't change the button")
        engine.end(at: t0 + 3 * minute)
        #expect(refreshes == 2)

        engine.start(subjectID: nil, targetSeconds: nil, at: t0 + hour)
        engine.cancel()
        #expect(refreshes == 4)
    }

    @Test func lockScreenShowsTheCurrentSound() {
        let h = Harness()
        h.config.sound = .brown
        let engine = h.makeEngine()
        engine.start(subjectID: nil, targetSeconds: nil, at: t0)
        #expect(h.live.states.last?.sound == .brown)

        h.config.sound = .ocean
        engine.soundSettingChanged()
        #expect(h.live.states.last?.sound == .ocean)
        #expect(h.keepAlive.sound == .ocean)

        engine.pause(at: t0 + minute)
        #expect(h.live.states.last?.phase == .onBreak)
        #expect(h.live.states.last?.sound == .ocean)
    }

    @Test func controlCenterFlagRoundTripsThroughTheKeychain() {
        let before = SharedSessionFlag.isRunning
        defer { SharedSessionFlag.isRunning = before }
        SharedSessionFlag.isRunning = true
        #expect(SharedSessionFlag.isRunning)
        SharedSessionFlag.isRunning = false
        #expect(!SharedSessionFlag.isRunning)
        SharedSessionFlag.isRunning = true
        #expect(SharedSessionFlag.isRunning, "Turning it back on updates the existing item")
    }
}
