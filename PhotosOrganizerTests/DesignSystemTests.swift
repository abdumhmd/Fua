import Testing
@testable import PhotosOrganizer

@MainActor
struct DesignSystemTests {
    @Test func contrastMatchesKnownValues() {
        #expect(abs(DS.contrast(0x000000, 0xFFFFFF) - 21) < 0.01)
        #expect(abs(DS.contrast(0x777777, 0xFFFFFF) - 4.48) < 0.01)
    }

    @Test(arguments: DS.textTones)
    func textTonesMeetWCAGAA(tone: DS.Tone) {
        #expect(DS.contrast(tone.light, DS.paper.light) >= 4.5, "\(tone.id) light")
        #expect(DS.contrast(tone.dark, DS.paper.dark) >= 4.5, "\(tone.id) dark")
    }

    @Test func textOnAccentMeetsWCAGAA() {
        #expect(DS.contrast(DS.onAccent.light, DS.accent.light) >= 4.5)
        #expect(DS.contrast(DS.onAccent.dark, DS.accent.dark) >= 4.5)
    }

    @Test func spacingIsOnThe4ptGridAndRadiiStaySmall() {
        #expect(DS.Space.all.allSatisfy { $0.truncatingRemainder(dividingBy: 4) == 0 })
        #expect(DS.Radius.all.allSatisfy { $0 <= 10 })
    }
}
