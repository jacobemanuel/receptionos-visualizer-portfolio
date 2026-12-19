import simd
import XCTest
import ToothReturn

final class SeatTests: XCTestCase {
    let identity = simd_quatd(real: 1, imag: .zero)
    let turn = simd_quatd(angle: .pi / 2, axis: SIMD3(0, 0, 1))

    func assertFrame(_ found: Frame?, _ expected: Frame,
                     file: StaticString = #filePath, line: UInt = #line) throws {
        let value = try XCTUnwrap(found, file: file, line: line)
        XCTAssertLessThan(simd_distance(value.translation, expected.translation), 1e-9, file: file, line: line)
        XCTAssertEqual(value.scale, expected.scale, accuracy: 1e-9, file: file, line: line)
        // Opposite quaternion signs represent the same orientation.
        XCTAssertEqual(abs(simd_dot(value.rotation.vector, expected.rotation.vector)),
                       1, accuracy: 1e-9, file: file, line: line)
    }

    func testMovedSocketIsNotTheOriginalPoint() throws {
        let jaw = try XCTUnwrap(Frame(.zero, identity, 1))
        let tooth = try XCTUnwrap(Frame(SIMD3(2, 0, 0), identity, 1))
        let seat = try XCTUnwrap(Seat(owner: .upper, jawAtCapture: jaw, toothAtCapture: tooth))
        let moved = try XCTUnwrap(Frame(SIMD3(10, 3, 0), turn, 2))
        let expected = try XCTUnwrap(Frame(SIMD3(10, 7, 0), turn, 2))
        try assertFrame(seat.destination(on: .upper, currentFrame: moved), expected)
    }

    func testRejectsOppositeJaw() throws {
        let jaw = try XCTUnwrap(Frame(.zero, identity, 1))
        let seat = try XCTUnwrap(Seat(owner: .lower, jawAtCapture: jaw, toothAtCapture: jaw))
        XCTAssertNil(seat.destination(on: .upper, currentFrame: jaw))
    }

    func testNoncommutingRotations() throws {
        let roll = simd_quatd(angle: .pi / 3, axis: SIMD3(1, 0, 0))
        let jaw = try XCTUnwrap(Frame(SIMD3(4, 6, 8), turn, 2))
        let tooth = try XCTUnwrap(Frame(SIMD3(4, 8, 8), turn * roll, 1))
        let seat = try XCTUnwrap(Seat(owner: .lower, jawAtCapture: jaw, toothAtCapture: tooth))
        let now = try XCTUnwrap(Frame(SIMD3(1, 2, 3), roll, 3))
        let expected = try XCTUnwrap(Frame(SIMD3(4, 2, 3), roll * roll, 1.5))
        try assertFrame(seat.destination(on: .lower, currentFrame: now), expected)
    }

    func testRelativePoseSurvivesAChangeOfWorldFrame() throws {
        let jaw = try XCTUnwrap(Frame(SIMD3(3, -1, 7), turn, 1.75))
        let tooth = try XCTUnwrap(Frame(SIMD3(3, 8, 2), identity, 0.9))
        let seat = try XCTUnwrap(Seat(owner: .upper, jawAtCapture: jaw, toothAtCapture: tooth))
        for index in 0..<72 {
            let spin = simd_quatd(angle: Double(index) * .pi / 36, axis: simd_normalize(SIMD3(1, 2, 3)))
            for size in [0.25, 1.0, 3.5] {
                let world = try XCTUnwrap(Frame(SIMD3(7, 4, -2), spin, size))
                let moved = try XCTUnwrap(world.place(jaw))
                try assertFrame(seat.destination(on: .upper, currentFrame: moved),
                                XCTUnwrap(world.place(tooth)))
            }
        }
    }

    func testRepeatedInspectionCannotRedefineTheSeat() throws {
        let jaw = try XCTUnwrap(Frame(.zero, turn, 1.0))
        let tooth = try XCTUnwrap(Frame(SIMD3(1, 2, 3), identity, 0.75))
        let seat = try XCTUnwrap(Seat(owner: .lower, jawAtCapture: jaw, toothAtCapture: tooth))
        let displaced = try XCTUnwrap(Frame(SIMD3(-7, 8, 1), identity, 25))
        _ = seat.destination(on: .lower, currentFrame: displaced)
        try assertFrame(seat.destination(on: .lower, currentFrame: jaw), tooth)
    }

    func testInvalidFramesCannotBeUsed() {
        for scale in [Double.nan, .infinity, -1, 0, 1e-18] {
            XCTAssertNil(Frame(.zero, identity, scale))
        }
        XCTAssertNil(Frame(.zero, simd_quatd(vector: .zero), 1))
        XCTAssertNil(Frame(SIMD3(.infinity, 0, 0), identity, 1))
    }
}
