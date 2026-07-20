import SwiftUI

// MARK: - LiveFilterOverlay
// Overlay shown on top of the live camera preview.
// Mistake filters use the exact same drawing code as the export pipeline;
// color filters are approximated with translucent tints (the true colors are
// applied in the editor after capture).

struct LiveFilterOverlay: View {
    let filter: FilterType
    let intensity: Double

    @State private var overlayImage: UIImage?
    @State private var renderedKey: String = ""

    var body: some View {
        GeometryReader { geo in
            ZStack {
                if filter.isMistake, let overlayImage {
                    Image(uiImage: overlayImage)
                        .resizable()
                        .frame(width: geo.size.width, height: geo.size.height)
                } else if filter.isColor {
                    colorApproximation
                }
            }
            .allowsHitTesting(false)
            .onAppear { refresh(size: geo.size) }
            .onChange(of: filter) { refresh(size: geo.size) }
            .onChange(of: intensity) { refresh(size: geo.size) }
            .onChange(of: geo.size) { refresh(size: geo.size) }
        }
    }

    private func refresh(size: CGSize) {
        guard filter.isMistake else {
            overlayImage = nil
            renderedKey = ""
            return
        }
        let key = "\(filter.rawValue)-\(Int(intensity * 100))-\(Int(size.width))x\(Int(size.height))"
        guard key != renderedKey else { return }
        renderedKey = key
        let f = filter, i = intensity
        Task.detached(priority: .userInitiated) {
            let image = FilterRenderer.mistakeOverlayImage(filter: f, intensity: i, size: size)
            await MainActor.run {
                if renderedKey == key { overlayImage = image }
            }
        }
    }

    @ViewBuilder
    private var colorApproximation: some View {
        let k = max(0, min(1, intensity))
        switch filter {
        case .sepia:
            Color(red: 0.62, green: 0.45, blue: 0.26).opacity(0.62 * k)
                .blendMode(.color)
        case .warm:
            Color(red: 1.0, green: 0.55, blue: 0.15).opacity(0.38 * k).blendMode(.overlay)
        case .cool:
            Color(red: 0.15, green: 0.4, blue: 1.0).opacity(0.38 * k).blendMode(.overlay)
        case .faded:
            Color(white: 0.78).opacity(0.6 * k).blendMode(.saturation)
        case .sunny:
            Color(red: 1.0, green: 0.82, blue: 0.45).opacity(0.45 * k)
                .blendMode(.overlay)
        case .mint:
            Color(red: 0.45, green: 1.0, blue: 0.7).opacity(0.34 * k)
                .blendMode(.overlay)
        default:
            EmptyView()
        }
    }
}

// MARK: - FilterStrip
// Horizontal filter picker, shared by camera and editor.
// Instagram-style: round previews with a selection ring, label below,
// haptic tick on change.

struct FilterStrip: View {
    @Environment(Settings.self) private var settings
    @Binding var selection: FilterType

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 16) {
                    diceCircle
                    ForEach(FilterType.allCases) { filter in
                        circle(for: filter)
                            .id(filter)
                    }
                }
                .padding(.horizontal, 18)
                .padding(.vertical, 10)
            }
            .sensoryFeedback(.selection, trigger: selection)
            .onAppear {
                proxy.scrollTo(selection, anchor: .center)
            }
            .onChange(of: selection) {
                withAnimation(.spring(response: 0.35)) {
                    proxy.scrollTo(selection, anchor: .center)
                }
            }
        }
    }

    private var diceCircle: some View {
        Button {
            withAnimation(.spring(response: 0.3)) { selection = .random() }
        } label: {
            VStack(spacing: 6) {
                ZStack {
                    Circle()
                        .fill(.white.opacity(0.14))
                        .background(Circle().fill(.ultraThinMaterial))
                    Text("🎲").font(.system(size: 24))
                }
                .frame(width: 58, height: 58)
                .overlay(
                    Circle().strokeBorder(.white.opacity(0.30),
                                          style: StrokeStyle(lineWidth: 1.5, dash: [4, 4]))
                )

                Text("Zufall")
                    .font(.system(size: 10.5, weight: .semibold, design: .rounded))
                    .foregroundStyle(.white.opacity(0.85))
            }
        }
        .buttonStyle(.plain)
    }

    private func circle(for filter: FilterType) -> some View {
        let isSelected = selection == filter
        return Button {
            withAnimation(.spring(response: 0.3)) { selection = filter }
        } label: {
            VStack(spacing: 6) {
                ZStack {
                    Circle()
                        .fill(LinearGradient(colors: filter.chipGradient,
                                             startPoint: .topLeading,
                                             endPoint: .bottomTrailing))
                        .opacity(isSelected ? 1 : 0.75)
                    Text(filter.previewEmoji)
                        .font(.system(size: 24))
                }
                .frame(width: 58, height: 58)
                .overlay(
                    Circle()
                        .strokeBorder(isSelected ? Theme.orange : .white.opacity(0.22),
                                      lineWidth: isSelected ? 3 : 1)
                        .padding(isSelected ? -4 : 0)   // ring floats outside
                )
                .scaleEffect(isSelected ? 1.08 : 1)
                .shadow(color: .black.opacity(isSelected ? 0.35 : 0),
                        radius: 6, y: 3)

                Text(filter.displayName(settings.code))
                    .font(.system(size: 10.5,
                                  weight: isSelected ? .bold : .semibold,
                                  design: .rounded))
                    .foregroundStyle(isSelected ? Theme.orange : .white.opacity(0.85))
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .frame(width: 66)
            }
            .animation(.spring(response: 0.3), value: isSelected)
        }
        .buttonStyle(.plain)
    }
}
