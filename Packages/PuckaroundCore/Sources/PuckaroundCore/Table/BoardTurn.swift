/// **Which way the board is turned on its screen**, in degrees clockwise: 0
/// upright, ±90 laid along a wide screen, 180 upside down.
///
/// The screen's shape decides whether the board lies down, never the device:
/// a folding phone opened like a book calls itself upright on a wide screen,
/// and an iPad window can be any shape. On a wide screen the board lies the
/// way the device turned, or else the interface. On a tall one it stands,
/// magenta at the bottom of the interface — unless the device is held the
/// other way up from its interface (a phone's won't follow it upside down),
/// and then magenta goes to the top, which is the end the device is held from.
public enum BoardTurn {
    /// - Parameters:
    ///   - device: how far the device is turned from upright; nil when it
    ///     lies flat or doesn't say.
    ///   - interface: how far the interface is turned from the device's
    ///     upright.
    ///   - wide: whether the screen is wider than tall.
    public static func degrees(device: Double?, interface: Double, wide: Bool) -> Double {
        if wide {
            // The device first: it turns before its interface has followed.
            if let device, isQuarter(device) { return device }
            return isQuarter(interface) ? interface : 90
        }
        guard let device else { return 0 }
        let apart = (device - interface).truncatingRemainder(dividingBy: 360)
        return abs(apart) == 180 ? 180 : 0
    }

    /// Whether a turn lays the board on its side.
    public static func isQuarter(_ degrees: Double) -> Bool {
        abs(degrees.truncatingRemainder(dividingBy: 180)) == 90
    }
}
