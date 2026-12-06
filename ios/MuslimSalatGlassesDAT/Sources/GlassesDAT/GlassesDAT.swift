@_exported import GlassesCore
import MWDATCore

/// One place for the toolkit set-up the host app does at launch.
public enum GlassesDAT {
    /// Call once at launch, before anything else here. The host's Info.plist needs the `MWDAT` entries (Meta app id, client token,
    /// team id, URL scheme); see the README. With no app id the toolkit stays in Developer Mode, which is what testers use.
    public static func configure() throws {
        try Wearables.configure()
    }
}
