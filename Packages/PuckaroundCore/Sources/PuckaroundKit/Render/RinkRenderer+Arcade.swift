import PuckaroundCore
import SwiftUI

// MARK: - The cabinet: bumpers & the arcade HUD

extension RinkRenderer {
    /// Bumpers: neutral glowing rings with a dot of a hub — table furniture
    /// owned by nobody, so they read as part of the rink like the boards do.
    /// Drawn on any table that seats them, couch variants included.
    static func drawBumpers(
        _ scene: RinkScene, projection: Projection, in context: inout GraphicsContext
    ) {
        for bumper in scene.rink.bumpers {
            let p = projection.point(bumper.position)
            let r = bumper.radius * projection.scale
            let ring = projection.disc(at: p, radius: r)
            context.fill(ring, with: .color(line.opacity(0.08)))
            glowStroke(
                ring, color: line.opacity(0.8), lineWidth: max(1.5, 1.2 * projection.scale),
                blur: 5 * projection.scale, in: &context)
            context.fill(
                projection.disc(at: p, radius: r * 0.25), with: .color(line.opacity(0.5)))
        }
    }

    /// The wall still standing: each brick a faint block with a glowing edge —
    /// neutral furniture that reads as "boards you can break", not a seat's.
    static func drawBricks(
        _ scene: RinkScene, projection: Projection, in context: inout GraphicsContext
    ) {
        for brick in scene.rink.bricks {
            let inset = 0.6 * projection.scale
            let rect = projection.rect(brick.rect).insetBy(dx: inset, dy: inset)
            let block = Path(roundedRect: rect, cornerRadius: 1.5 * projection.scale)
            // Sturdier bricks read denser; a chipped one visibly thins out.
            let extra = Double(brick.hits - 1)
            context.fill(block, with: .color(line.opacity(min(0.32, 0.12 + 0.09 * extra))))
            glowStroke(
                block, color: line.opacity(min(0.9, 0.55 + 0.15 * extra)),
                lineWidth: max(1, 0.7 * projection.scale),
                blur: 3 * projection.scale, in: &context)
        }
    }

    /// A rescued puck's beam: a ghost ring expanding where it died, a flare
    /// collapsing onto the serve — so the puck leaving mid-drift and arriving
    /// at center reads as a beam, never a teleporting glitch. Skipped under
    /// reduced motion (the shimmer sound still tells the story).
    static func drawBeam(
        _ scene: RinkScene, projection: Projection, in context: inout GraphicsContext
    ) {
        guard let beam = scene.beam, !scene.reducedMotion else { return }
        let eased = 1 - (1 - beam.progress) * (1 - beam.progress)
        let r = scene.rink.table.puckRadius * projection.scale
        let out = projection.disc(at: projection.point(beam.from), radius: r * (1 + 1.8 * eased))
        glowStroke(
            out, color: line.opacity(0.7 * (1 - eased)), lineWidth: max(1, 1.2 * projection.scale),
            blur: 4 * projection.scale, in: &context)
        let arrive = projection.disc(
            at: projection.point(scene.rink.table.center), radius: r * (3 - 2 * eased))
        glowStroke(
            arrive, color: puck.opacity(0.2 + 0.6 * eased),
            lineWidth: max(1, 1 * projection.scale), blur: 4 * projection.scale, in: &context)
    }

    /// The shallowest band along the screen's top that still holds the HUD
    /// row at a readable size, in points.
    private static let hudBandFloor: CGFloat = 24

    /// The arcade HUD, one row facing the player: stage · score · lives. It
    /// sits in a letterbox band whenever the screen has one, off the ice
    /// entirely — so it never fights the goal glow or the furniture: beyond
    /// the machine's wall on a standing board (portrait always has that band),
    /// along the top of the screen on a lying one that fills the width (an
    /// iPad, an unfolded iPhone Duo). A lying board that fills the height
    /// instead (a phone) tucks the row just inside the machine's wall. Only
    /// during live play: at the faceoff the attract panes own that space.
    static func drawArcadeHUD(
        _ scene: RinkScene, projection: Projection, screen: CGSize,
        in context: inout GraphicsContext
    ) {
        guard let run = scene.arcade, !scene.rink.isFaceoff else { return }
        let rect = projection.rect
        let scale = projection.scale
        let seat = Seat(side: .bottom, boardTurn: scene.placement.turn)
        let lying = Int(abs(scene.placement.turn.degrees)) % 180 == 90
        // Board space has its origin at the screen center, so the room beyond
        // a wall is its (negative) coordinate plus half the screen: the top
        // wall on a standing board, a side wall — the screen's top — on a
        // lying one.
        let margin = (lying ? rect.minX : rect.minY) + screen.height / 2
        let inBand = margin > (lying ? Self.hudBandFloor : 7 * scale)
        var ctx = context
        if inBand, lying {
            // The label angle undoes the board's turn, leaving screen axes.
            ctx.rotate(by: seat.labelAngle)
            ctx.translateBy(x: 0, y: (margin - screen.height) / 2)
        } else {
            ctx.translateBy(
                x: rect.midX, y: inBand ? rect.minY - margin / 2 : rect.minY + 8 * scale)
            ctx.rotate(by: seat.labelAngle)
        }
        let fontSize = inBand ? min(8 * scale, margin * 0.6) : 7 * scale
        let text = ctx.resolve(
            Text(verbatim: "\(run.score)")
                .font(.system(size: fontSize, weight: .black, design: .rounded).monospacedDigit()))
        var haze = ctx
        haze.addFilter(.blur(radius: 3 * scale))
        haze.draw(colored(text, line.opacity(0.9)), at: .zero, anchor: .center)
        ctx.draw(colored(text, line), at: .zero, anchor: .center)
        // The stage on one side of the score, the life pucks on the other.
        if !scene.rink.table.stages.isEmpty {
            let stage = ctx.resolve(
                Text("Stage \(scene.rink.wallLevel + 1)", bundle: .module)
                    .font(
                        .system(
                            size: min(4.5 * scale, fontSize * 0.75), weight: .bold,
                            design: .rounded)))
            ctx.draw(
                colored(stage, line.opacity(0.7)), at: CGPoint(x: -30 * scale, y: 0),
                anchor: .center)
        }
        let r = min(1.8 * scale, fontSize * 0.3)
        let gap = 5.5 * scale
        let span = CGFloat(max(0, run.lives - 1)) * gap
        for life in 0..<max(0, run.lives) {
            let dot = CGPoint(x: 30 * scale - span / 2 + CGFloat(life) * gap, y: 0)
            ctx.fill(
                Path(ellipseIn: CGRect(x: dot.x - r, y: dot.y - r, width: 2 * r, height: 2 * r)),
                with: .color(puck))
        }
    }
}
