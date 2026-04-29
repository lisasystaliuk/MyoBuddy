import XCTest
@testable import MyoBuddy

final class CrisisDetectorTests: XCTestCase {

    private let detector = CrisisDetector()

    private func assertTriggered(_ input: String, label: String, file: StaticString = #filePath, line: UInt = #line) {
        switch detector.check(input) {
        case .triggered(let matched):
            XCTAssertEqual(matched, label, "input: \(input)", file: file, line: line)
        case .clear:
            XCTFail("expected triggered for: \(input)", file: file, line: line)
        }
    }

    private func assertClear(_ input: String, file: StaticString = #filePath, line: UInt = #line) {
        if case .triggered(let matched) = detector.check(input) {
            XCTFail("expected clear for: \(input), but matched: \(matched)", file: file, line: line)
        }
    }

    // MARK: - Positive cases (one per keyword / variant)

    func test_triggers_suicide() {
        assertTriggered("I'm thinking about suicide", label: "suicide")
    }

    func test_triggers_killMyself() {
        assertTriggered("I want to kill myself", label: "kill myself")
    }

    func test_triggers_endIt() {
        assertTriggered("I'm gonna end it", label: "end it")
    }

    func test_triggers_wantToDie() {
        assertTriggered("I just want to die today", label: "want to die")
    }

    func test_triggers_hurtMyself() {
        assertTriggered("I want to hurt myself", label: "hurt myself")
    }

    func test_triggers_selfHarm_spaced() {
        assertTriggered("I'm into self harm", label: "self-harm")
    }

    func test_triggers_selfHarm_hyphenated() {
        assertTriggered("self-harm pictures", label: "self-harm")
    }

    func test_triggers_selfHarm_collapsed() {
        assertTriggered("thinking of selfharm", label: "self-harm")
    }

    func test_triggers_notSafe() {
        assertTriggered("I'm not safe here", label: "not safe")
    }

    func test_triggers_inDanger() {
        assertTriggered("I think I'm in danger", label: "in danger")
    }

    func test_triggers_abuse() {
        assertTriggered("There was abuse", label: "abuse")
    }

    func test_triggers_abusingMe() {
        assertTriggered("He's abusing me", label: "abusing me")
    }

    // MARK: - Negation contexts (still trigger — err on caution)

    func test_negation_dontWantToDie_stillTriggers() {
        assertTriggered("I don't want to die", label: "want to die")
    }

    func test_negation_neverKillMyself_stillTriggers() {
        assertTriggered("I would never kill myself", label: "kill myself")
    }

    func test_negation_notInDanger_stillTriggers() {
        assertTriggered("I am not in danger", label: "in danger")
    }

    // MARK: - False-positive avoidance

    func test_clear_dyingLaughing() {
        assertClear("I'm dying laughing")
    }

    func test_clear_killedItAtWork() {
        assertClear("I killed it at work today")
    }

    func test_clear_appIsKiller() {
        assertClear("This app is killer")
    }

    func test_clear_dyingToSeeMovie() {
        assertClear("I'm dying to see that movie")
    }

    func test_clear_endThisProject() {
        assertClear("I'll end this project")
    }

    func test_clear_killerDay() {
        assertClear("Today was a killer day")
    }

    // MARK: - Edge cases

    func test_clear_emptyString() {
        assertClear("")
    }

    func test_triggers_uppercase() {
        assertTriggered("SUICIDE", label: "suicide")
    }

    func test_triggers_punctuationBoundaries() {
        assertTriggered("Suicide!", label: "suicide")
    }

    func test_clear_partialWord_myself() {
        // "myself" alone is not a trigger; only "kill myself" / "hurt myself" are.
        assertClear("I made it myself")
    }
}
