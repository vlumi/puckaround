import XCTest

@testable import PuckaroundCore

final class BoardTurnTests: XCTestCase {
    /// A phone held upright or on either side: the interface follows it.
    func testTheBoardFollowsThePhone() {
        XCTAssertEqual(BoardTurn.degrees(device: 0, interface: 0, wide: false), 0)
        XCTAssertEqual(BoardTurn.degrees(device: 90, interface: 90, wide: true), 90)
        XCTAssertEqual(BoardTurn.degrees(device: -90, interface: -90, wide: true), -90)
    }

    /// A phone's interface won't follow it upside down: the board turns
    /// instead, so magenta stays at the end the phone is held from.
    func testUpsideDownUnderAnUprightInterfaceTurnsTheBoard() {
        XCTAssertEqual(BoardTurn.degrees(device: 180, interface: 0, wide: false), 180)
    }

    /// Where the interface does follow (an iPad), it has already turned the
    /// board with it.
    func testAnInterfaceThatFollowedUpsideDownKeepsTheBoardUpright() {
        XCTAssertEqual(BoardTurn.degrees(device: 180, interface: 180, wide: false), 0)
    }

    /// An unfolded iPhone Duo is a quarter off its own interface both ways
    /// up; the board goes by the screen.
    func testAFoldingPhoneGoesByItsScreen() {
        XCTAssertEqual(BoardTurn.degrees(device: 0, interface: 90, wide: true), 90)
        XCTAssertEqual(BoardTurn.degrees(device: 90, interface: 180, wide: false), 0)
        XCTAssertEqual(BoardTurn.degrees(device: -90, interface: 0, wide: false), 0)
    }

    /// Turned on its side with rotation locked, the screen is still tall and
    /// the board stays standing.
    func testALockedInterfaceKeepsTheBoardStanding() {
        XCTAssertEqual(BoardTurn.degrees(device: 90, interface: 0, wide: false), 0)
    }

    /// Turned upside down out of landscape, the board stays lying as it was.
    func testAWideScreenLiesWithTheInterfaceWhenTheDeviceStands() {
        XCTAssertEqual(BoardTurn.degrees(device: 180, interface: -90, wide: true), -90)
    }

    /// Flipped end for end, the device says so before its interface follows.
    func testAWideScreenLiesWithTheDeviceFirst() {
        XCTAssertEqual(BoardTurn.degrees(device: 90, interface: -90, wide: true), 90)
    }

    /// Flat on the table, the device says nothing.
    func testAFlatDeviceGoesByTheInterface() {
        XCTAssertEqual(BoardTurn.degrees(device: nil, interface: -90, wide: true), -90)
        XCTAssertEqual(BoardTurn.degrees(device: nil, interface: 0, wide: false), 0)
        XCTAssertEqual(BoardTurn.degrees(device: nil, interface: 180, wide: false), 0)
    }

    /// A window shaped against its interface (an iPad window dragged narrow
    /// or wide): the shape alone decides.
    func testTheScreenShapeDecidesAgainstTheInterface() {
        XCTAssertEqual(BoardTurn.degrees(device: 90, interface: 90, wide: false), 0)
        XCTAssertEqual(BoardTurn.degrees(device: 0, interface: 0, wide: true), 90)
    }

    func testQuarterTurns() {
        XCTAssertTrue(BoardTurn.isQuarter(90))
        XCTAssertTrue(BoardTurn.isQuarter(-90))
        XCTAssertFalse(BoardTurn.isQuarter(0))
        XCTAssertFalse(BoardTurn.isQuarter(180))
    }
}
