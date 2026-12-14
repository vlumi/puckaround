import PuckaroundCore
import SwiftUI

#if os(iOS)
import Combine
import UIKit
#endif

/// How far the board is turned on its screen, for the device as it is held
/// right now — `BoardTurn` has the rule. Degrees clockwise; 0 upright. Both
/// the physical device and the interface are read: a phone's interface refuses
/// to follow it upside down, and a flat or unknown device says nothing, so
/// laying the phone down mid-game doesn't snap the board around. iOS-only; 0
/// on macOS (where `swift test` builds the Kit).
enum InterfaceTurn {
    static func degrees(in screen: CGSize) -> Double {
        #if os(iOS)
        BoardTurn.degrees(
            device: deviceDegrees, interface: interfaceDegrees,
            wide: screen.width > screen.height)
        #else
        0
        #endif
    }

    #if os(iOS)
    /// How far the physical device is turned from upright; nil when it lies
    /// flat or doesn't say.
    private static var deviceDegrees: Double? {
        switch UIDevice.current.orientation {
        case .landscapeLeft: return -90
        case .landscapeRight: return 90
        case .portraitUpsideDown: return 180
        case .portrait: return 0
        default: return nil
        }
    }

    /// How far the interface is turned from the device's upright. (Interface
    /// landscapeLeft is device landscapeRight; the two enums name the same
    /// physical hold from opposite ends.)
    private static var interfaceDegrees: Double {
        switch scene?.interfaceOrientation ?? .portrait {
        case .landscapeLeft: return 90
        case .landscapeRight: return -90
        case .portraitUpsideDown: return 180
        default: return 0
        }
    }

    private static var scene: UIWindowScene? {
        UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first
    }

    /// Fires when the interface has turned (or its window changed otherwise).
    static var interfaceChanges: AnyPublisher<Void, Never> {
        guard let scene else { return Empty().eraseToAnyPublisher() }
        return scene.publisher(for: \.effectiveGeometry, options: [.new])
            .map { _ in }
            .receive(on: DispatchQueue.main)
            .eraseToAnyPublisher()
    }
    #endif
}

extension View {
    /// Runs `act` whenever the device or its interface turns, so the board can
    /// re-place itself — including the flips (left↔right, up↔down) that don't
    /// change the view's size and so escape a size-change hook. The interface
    /// follows the device a beat later, and the board's turn reads both.
    /// Inert off iOS.
    func onDeviceOrientationChange(_ act: @escaping () -> Void) -> some View {
        #if os(iOS)
        return
            onAppear {
                UIDevice.current.beginGeneratingDeviceOrientationNotifications()
            }
            // Balanced with the begin above — UIKit reference-counts these, so an
            // unpaired begin would leave the accelerometer polling forever.
            .onDisappear {
                UIDevice.current.endGeneratingDeviceOrientationNotifications()
            }
            .onReceive(
                NotificationCenter.default.publisher(
                    for: UIDevice.orientationDidChangeNotification)
            ) { _ in act() }
            .onReceive(InterfaceTurn.interfaceChanges) { act() }
        #else
        return self
        #endif
    }
}
