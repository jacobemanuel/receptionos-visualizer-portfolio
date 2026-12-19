// A standalone example using synthetic positions and uniform scales.
import simd

/// A right-handed frame with a positive, uniform display scale.
public struct Frame {
    public let translation: SIMD3<Double>
    public let rotation: simd_quatd
    public let scale: Double

    public init?(_ translation: SIMD3<Double>, _ rotation: simd_quatd, _ scale: Double) {
        let norm = rotation.length
        guard translation.x.isFinite, translation.y.isFinite, translation.z.isFinite,
              norm.isFinite, norm > 1e-12, scale.isFinite, scale > 1e-12 else { return nil }
        self.translation = translation
        self.rotation = rotation.normalized
        self.scale = scale
    }

    /// Convert a child frame to coordinates local to this frame.
    public func localFrame(of child: Frame) -> Frame? {
        let inv = rotation.inverse
        return Frame(inv.act(child.translation - translation) / scale,
                     inv * child.rotation, child.scale / scale)
    }

    public func place(_ local: Frame) -> Frame? {
        Frame(translation + rotation.act(local.translation * scale),
              rotation * local.rotation, scale * local.scale)
    }
}

/// The offset is measured once, while the tooth is still seated.
public struct Seat {
    public enum Jaw { case upper, lower }

    private let owner: Jaw
    private let offset: Frame

    public init?(owner: Jaw, jawAtCapture: Frame, toothAtCapture: Frame) {
        guard let local = jawAtCapture.localFrame(of: toothAtCapture) else { return nil }
        self.owner = owner
        self.offset = local
    }

    /// Moving or enlarging the loose tooth cannot change its destination.
    public func destination(on jaw: Jaw, currentFrame: Frame) -> Frame? {
        guard jaw == owner else { return nil }
        return currentFrame.place(offset)
    }
}
