import AppKit
import SwiftUI

struct AboutView: View {
    @Environment(\.colorScheme) private var colorScheme

    private static func logo(_ name: String) -> NSImage? {
        Bundle.main.url(forResource: name, withExtension: "png").flatMap { NSImage(contentsOf: $0) }
    }

    private var version: String {
        let short = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "0.2.0"
        let build = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "1"
        return "Version \(short) (Build \(build))"
    }

    var body: some View {
        ZStack {
            Rectangle().fill(.ultraThinMaterial).ignoresSafeArea()
            VStack(spacing: 24) {
                HStack(spacing: 32) {
                    if let logo = Self.logo("AboutLogo1") {
                        Image(nsImage: logo).resizable().scaledToFit().frame(width: 100, height: 100)
                    }
                    Divider().frame(height: 74).opacity(0.3)
                    if let logo = Self.logo("AboutLogo2") {
                        // Black line-art portrait: inverted to white in Dark Mode so it stays visible.
                        Image(nsImage: logo).resizable().scaledToFit().frame(width: 100, height: 100)
                            .colorInvert(colorScheme == .dark)
                    }
                }
                .accessibilityHidden(true)

                VStack(spacing: 6) {
                    Image(nsImage: NSApp.applicationIconImage)
                        .resizable().scaledToFit().frame(width: 56, height: 56)
                        .accessibilityHidden(true)
                    Text("SK Origami").font(.system(size: 28, weight: .bold, design: .rounded))
                    Text("Archives, disk images, DICOM discs and Nikon NEF, all on your Mac.")
                        .foregroundStyle(.secondary).multilineTextAlignment(.center)
                    Text(version)
                        .font(.system(.caption, design: .monospaced)).foregroundStyle(.tertiary)
                }

                VStack(spacing: 8) {
                    Text("© 2026 Siveesh Kodapully").font(.callout).foregroundStyle(.secondary)
                    HStack(spacing: 14) {
                        Link("www.siveesh.com", destination: URL(string: "https://www.siveesh.com")!)
                        Text("•").foregroundStyle(.tertiary)
                        Link("siveesh@learnwithsk.com", destination: URL(string: "mailto:siveesh@learnwithsk.com")!)
                    }
                    .font(.callout)
                    Text("Open source under GPL-3.0")
                        .font(.caption).foregroundStyle(.tertiary)
                }
            }
            .padding(36)
        }
        .frame(width: 480, height: 460)
    }
}

private extension View {
    @ViewBuilder func colorInvert(_ enabled: Bool) -> some View {
        if enabled { self.colorInvert() } else { self }
    }
}
