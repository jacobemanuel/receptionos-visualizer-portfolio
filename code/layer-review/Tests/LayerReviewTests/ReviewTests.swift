import XCTest
import LayerReview

final class ReviewTests: XCTestCase {
    typealias Layer = Review.Layer
    let layers: [Layer] = [
        .init("z", .face, confirmedGroup: "demo"),
        .init("a", .face, confirmedGroup: "demo"),
        .init("u", .upper, confirmedGroup: "demo"),
        .init("l", .lower, confirmedGroup: "demo"),
        .init("b", .bone, confirmedGroup: "demo")
    ]
    let pair: Set<String> = ["a", "z"]

    func testStartingMasks() throws {
        for mask in 0..<32 {
            let start = Set(layers.enumerated().compactMap { i, layer in
                mask & (1 << i) == 0 ? nil : layer.id
            })
            let review = Review(revision: 10, members: layers, visible: start)
            if mask == 0 {
                XCTAssertNil(review)
                continue
            }
            let session = try XCTUnwrap(review)
            XCTAssertEqual(session.visible(.first, at: 10, selected: pair), ["z"])
            XCTAssertEqual(session.visible(.second, at: 10, selected: pair), ["a"])
            let expected = start.intersection(["u", "l", "b"])
            let available = !expected.isEmpty && expected != start
            XCTAssertEqual(session.visible(.inside, at: 10), available ? expected : nil)
            XCTAssertEqual(session.visible(.restore, at: 10), start, "mask \(mask)")
        }
    }

    func testAnInitiallyHiddenFaceStaysHiddenAfterRestore() throws {
        let review = try XCTUnwrap(Review(revision: 2, members: layers, visible: ["z", "u"]))
        XCTAssertEqual(review.visible(.second, at: 2, selected: pair), ["a"])
        XCTAssertEqual(review.visible(.inside, at: 2), ["u"])
        XCTAssertEqual(review.visible(.restore, at: 2), ["z", "u"])
        XCTAssertNotEqual(review.visible(.restore, at: 2), Set(layers.map(\.id)))
    }

    func testUnrecognisedLayersDoNotParticipate() throws {
        let extras = [Layer("x", .other, confirmedGroup: "demo"),
                      Layer("y", .other, confirmedGroup: "demo")]
        let review = try XCTUnwrap(Review(revision: 1, members: layers + extras,
                                          visible: ["x", "z", "b"]))
        XCTAssertEqual(review.visible(.inside, at: 1), ["x", "b"])
        XCTAssertEqual(review.visible(.second, at: 1, selected: pair), ["x", "a"])
        XCTAssertNil(review.visible(.first, at: 1, selected: ["x", "y"]))
    }

    func testRejectsWrongSelections() throws {
        let review = try XCTUnwrap(Review(revision: 1, members: layers, visible: ["b"]))
        for ids: Set<String> in [["u", "l"], ["z"], ["a", "z", "u"], ["z", "unknown"]] {
            XCTAssertNil(review.visible(.second, at: 1, selected: ids))
        }
    }

    func testSceneReplacementInvalidatesEveryChoice() throws {
        let review = try XCTUnwrap(Review(revision: 1, members: layers, visible: ["b", "a"]))
        for choice: Review.Choice in [.first, .second, .inside, .restore] {
            XCTAssertNil(review.visible(choice, at: 2, selected: pair))
        }
    }

    func testRequiresUnambiguousMembership() {
        for extra in [layers[0], Layer("", .bone, confirmedGroup: "demo"),
                      Layer("i", .lower, confirmedGroup: "elsewhere"),
                      Layer("i", .upper, confirmedGroup: nil)] {
            XCTAssertNil(Review(revision: 1, members: layers + [extra], visible: ["u"]))
        }
        XCTAssertNil(Review(revision: 1, members: layers, visible: ["u", "missing"]))
        XCTAssertNil(Review(revision: 1, members: [layers[0]], visible: ["z"]))
    }
}
