import AppKit
import SwiftUI

// MARK: - "The quiet reading desk" design tokens
//
// Native Mac bones, reading-app soul: warm paper surfaces, ink-brown text
// (never pure black/white), New York serif for anything the reader wrote or
// highlighted, SF for chrome. Dark mode is a warm charcoal night-read, not an
// IDE blue-black.

extension Color {

    /// A color that resolves per-appearance (light/dark) like an asset color.
    static func dynamic(light: String, dark: String) -> Color {
        Color(nsColor: NSColor(name: nil) { appearance in
            let isDark = appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua
            return NSColor(hex: isDark ? dark : light)
        })
    }

    // Surfaces
    static let paper = dynamic(light: "#FBF7F0", dark: "#1C1A17")
    static let paperRaised = dynamic(light: "#FFFDF8", dark: "#26231F")
    static let paperInset = dynamic(light: "#F3EDE2", dark: "#141210")

    // Text
    static let ink = dynamic(light: "#2B2622", dark: "#EDE7DC")
    static let inkSecondary = dynamic(light: "#6F6659", dark: "#A79E90")
    static let inkFaint = dynamic(light: "#9A9083", dark: "#6E675C")

    // Accent — deep terracotta, like a clothbound spine.
    static let spine = dynamic(light: "#A34A2A", dark: "#D07850")

    // Physical-marker highlight tones (match Kobo colour codes).
    static func marker(_ code: Int) -> Color {
        switch code {
        case 1: return dynamic(light: "#E4938E", dark: "#8F4A46") // coral
        case 2: return dynamic(light: "#AFD9A5", dark: "#4C6B45") // green
        case 3: return dynamic(light: "#8DBBFF", dark: "#3D5A85") // blue
        default: return dynamic(light: "#FBDA83", dark: "#8A713A") // yellow
        }
    }
}

extension NSColor {
    convenience init(hex: String) {
        var value: UInt64 = 0
        Scanner(string: String(hex.dropFirst())).scanHexInt64(&value)
        self.init(
            srgbRed: CGFloat((value >> 16) & 0xFF) / 255,
            green: CGFloat((value >> 8) & 0xFF) / 255,
            blue: CGFloat(value & 0xFF) / 255,
            alpha: 1)
    }
}

// MARK: - Type scale

enum Type {
    /// New York — the reading voice: highlights, titles, headwords.
    static func reading(_ size: CGFloat, weight: Font.Weight = .regular) -> Font {
        .system(size: size, weight: weight, design: .serif)
    }

    /// SF — the chrome voice: labels, captions, controls.
    static func chrome(_ size: CGFloat, weight: Font.Weight = .regular) -> Font {
        .system(size: size, weight: weight)
    }
}

// MARK: - Shared pieces

/// Deterministic hash (String.hashValue is randomized per launch) used to give
/// each book a stable generated-cover hue.
func stableHash(_ string: String) -> Int {
    var hash = 5381
    for byte in string.utf8 {
        hash = ((hash << 5) &+ hash) &+ Int(byte)
    }
    return abs(hash)
}

/// A generated book cover: a warm spine-toned rectangle with the title set in
/// serif — the shelf look without needing cover art off the device.
struct GeneratedCover: View {
    let title: String
    let author: String?

    private var hue: Double {
        Double(stableHash(title) % 360) / 360.0
    }

    var body: some View {
        ZStack(alignment: .topLeading) {
            LinearGradient(
                colors: [
                    Color(hue: hue, saturation: 0.32, brightness: 0.45),
                    Color(hue: hue, saturation: 0.42, brightness: 0.30),
                ],
                startPoint: .topLeading, endPoint: .bottomTrailing)

            // Spine crease
            Rectangle()
                .fill(.black.opacity(0.22))
                .frame(width: 5)

            VStack(alignment: .leading, spacing: 6) {
                Text(title)
                    .font(Type.reading(15, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.94))
                    .lineLimit(4)
                    .multilineTextAlignment(.leading)
                if let author {
                    Text(author)
                        .font(Type.chrome(10))
                        .foregroundStyle(.white.opacity(0.65))
                        .lineLimit(2)
                }
            }
            .padding(.leading, 17)
            .padding([.top, .trailing, .bottom], 12)
        }
        .aspectRatio(2.0 / 3.0, contentMode: .fit)
        .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
        .shadow(color: .black.opacity(0.18), radius: 5, y: 3)
    }
}

/// Empty states written like a librarian, not an error dialog.
struct EmptyState: View {
    let systemImage: String
    let title: String
    let message: String

    var body: some View {
        VStack(spacing: 14) {
            Image(systemName: systemImage)
                .font(.system(size: 44, weight: .light))
                .foregroundStyle(Color.inkFaint)
            Text(title)
                .font(Type.reading(21, weight: .semibold))
                .foregroundStyle(Color.ink)
            Text(message)
                .font(Type.chrome(13))
                .foregroundStyle(Color.inkSecondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 340)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.paper)
    }
}

/// The "On your Kobo" connection pill shown at the bottom of the sidebar and
/// in the menu-bar popover.
struct DeviceStatusPill: View {
    let connected: Bool

    var body: some View {
        HStack(spacing: 7) {
            Circle()
                .fill(connected ? Color.green : Color.inkFaint)
                .frame(width: 7, height: 7)
            Text(connected ? "Kobo connected" : "No Kobo connected")
                .font(Type.chrome(11, weight: .medium))
                .foregroundStyle(connected ? Color.ink : Color.inkSecondary)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 5)
        .background(Capsule().fill(Color.paperInset))
    }
}
