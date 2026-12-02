import SwiftUI

// MARK: - Shake detection
// A hidden first-responder controller that reports device shakes, exposed as
// an `.onShake { }` view modifier.

struct ShakeDetector: UIViewControllerRepresentable {
    let onShake: () -> Void

    func makeUIViewController(context: Context) -> ShakeViewController {
        let vc = ShakeViewController()
        vc.onShake = onShake
        return vc
    }

    func updateUIViewController(_ vc: ShakeViewController, context: Context) {
        vc.onShake = onShake
    }

    final class ShakeViewController: UIViewController {
        var onShake: (() -> Void)?
        override var canBecomeFirstResponder: Bool { true }

        override func viewDidAppear(_ animated: Bool) {
            super.viewDidAppear(animated)
            becomeFirstResponder()
        }

        override func motionEnded(_ motion: UIEvent.EventSubtype, with event: UIEvent?) {
            if motion == .motionShake { onShake?() }
        }
    }
}

extension View {
    func onShake(perform: @escaping () -> Void) -> some View {
        background(ShakeDetector(onShake: perform).frame(width: 0, height: 0))
    }
}

// MARK: - EditableTextOverlay
// Interactive text sticker, shared by the photo and video editors.
// Rendered with the SAME relative metrics as the export pipeline:
// font size = relSize × image width, max width = 85 % of image width.

struct EditableTextOverlay: View {
    @Binding var item: TextItem
    let imageRect: CGRect
    /// Tap → opens the text/font/color editor for this item.
    let onTap: () -> Void
    /// New random quote (quote sticker only; nil hides the dice handle).
    let onShuffle: (() -> Void)?
    /// Back to the previously shown quote (nil hides the retour handle).
    var onPrevious: (() -> Void)? = nil
    /// Removes the sticker.
    let onDelete: () -> Void

    @State private var dragOffset: CGSize = .zero
    @State private var baseRelSize: CGFloat?
    @State private var baseRotation: Double?

    private var isInteracting: Bool {
        dragOffset != .zero || baseRelSize != nil || baseRotation != nil
    }

    var body: some View {
        let fontSize = item.relSize * imageRect.width
        let font = UIFont(name: item.fontName, size: fontSize)
        let isLight = UIColor(hex: item.colorHex).isLight

        Text(item.text)
            .font(font != nil ? Font(font!) : .system(size: fontSize, weight: .bold))
            .foregroundStyle(Color(hex: item.colorHex))
            .multilineTextAlignment(.center)
            .shadow(color: (isLight ? Color.black : Color.white).opacity(0.6),
                    radius: fontSize * 0.12,
                    y: fontSize * 0.05)
            .frame(width: imageRect.width * FilterRenderer.textMaxWidthFraction)
            .onTapGesture(perform: onTap)
            .overlay(alignment: .bottom) {
                HStack(spacing: 10) {
                    if let onPrevious {
                        handleButton("arrow.uturn.backward", action: onPrevious)
                    }
                    if let onShuffle {
                        handleButton("dice", action: onShuffle)
                    }
                    // Shuffle font + color right on the text.
                    handleButton("paintbrush.fill", action: randomizeStyle)
                    handleButton("xmark", action: onDelete)
                }
                .offset(y: 42)
                .opacity(isInteracting ? 0 : 1)
                .animation(.easeOut(duration: 0.15), value: isInteracting)
            }
            .rotationEffect(.degrees(item.rotation))
            .position(currentCenter)
            .gesture(dragGesture.simultaneously(with: resizeGesture)
                                 .simultaneously(with: rotateGesture))
    }

    /// Randomizes the font and color of this sticker in place.
    private func randomizeStyle() {
        if let f = Theme.fonts.randomElement()?.postScript { item.fontName = f }
        if let c = Theme.textColors.randomElement()?.hex { item.colorHex = c }
    }

    private func handleButton(_ icon: String,
                              action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: 12, weight: .bold))
                .foregroundStyle(.white)
                .frame(width: 28, height: 28)
                .background(Circle().fill(.black.opacity(0.6)))
                .overlay(Circle().strokeBorder(.white.opacity(0.35), lineWidth: 1))
        }
        .buttonStyle(.plain)
    }

    private var currentCenter: CGPoint {
        CGPoint(x: imageRect.minX + item.position.x * imageRect.width  + dragOffset.width,
                y: imageRect.minY + item.position.y * imageRect.height + dragOffset.height)
    }

    private var dragGesture: some Gesture {
        DragGesture()
            .onChanged { dragOffset = $0.translation }
            .onEnded { value in
                let newX = item.position.x + value.translation.width  / imageRect.width
                let newY = item.position.y + value.translation.height / imageRect.height
                item.position = CGPoint(x: min(max(newX, 0.02), 0.98),
                                        y: min(max(newY, 0.02), 0.98))
                dragOffset = .zero
            }
    }

    private var resizeGesture: some Gesture {
        MagnifyGesture()
            .onChanged { value in
                if baseRelSize == nil { baseRelSize = item.relSize }
                if let base = baseRelSize {
                    item.relSize = min(max(base * value.magnification, 0.02), 0.22)
                }
            }
            .onEnded { _ in baseRelSize = nil }
    }

    private var rotateGesture: some Gesture {
        RotateGesture()
            .onChanged { value in
                if baseRotation == nil { baseRotation = item.rotation }
                if let base = baseRotation {
                    item.rotation = base + value.rotation.degrees
                }
            }
            .onEnded { _ in baseRotation = nil }
    }
}

// MARK: - QuoteStyleStrip
// Horizontal style chips (Mix / Klassisch / Flachwitz / Anti / Vong, plus
// Festtage during the winter edition).
// Shown while a quote sticker is active; selecting a style reshuffles the quote.

struct QuoteStyleStrip: View {
    @Environment(Settings.self) private var settings
    @Binding var selection: QuoteStyle
    let onSelect: () -> Void

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(QuoteStyle.available()) { style in
                    let isOn = selection == style
                    Button {
                        selection = style
                        onSelect()
                    } label: {
                        Text("\(style.emoji) \(style.displayName(settings.code))")
                            .font(.system(size: 12, weight: .bold, design: .rounded))
                            .foregroundStyle(isOn ? .white : .white.opacity(0.75))
                            .padding(.horizontal, 12)
                            .padding(.vertical, 7)
                            .background(Capsule().fill(isOn ? Theme.orange : .white.opacity(0.14)))
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 16)
        }
        .sensoryFeedback(.selection, trigger: selection)
    }
}

// MARK: - TextEditSheet
// Reusable text + color + font editor, shared by both editors.

struct TextEditSheet: View {
    @Environment(Settings.self) private var settings
    @Environment(\.dismiss) private var dismiss

    let title: String
    let placeholder: String
    @Binding var text: String
    @Binding var fontName: String
    @Binding var colorHex: String
    let onDone: () -> Void

    var body: some View {
        NavigationStack {
            Form {
                Section(settings.t(.yourText)) {
                    TextField(placeholder, text: $text, axis: .vertical)
                        .lineLimit(1...4)
                }
                Section(settings.t(.color)) {
                    colorRow
                }
                Section(settings.t(.font)) {
                    Picker(settings.t(.font), selection: $fontName) {
                        ForEach(Theme.fonts) { font in
                            Text(font.name)
                                .font(UIFont(name: font.postScript, size: 17)
                                    .map(Font.init) ?? .body)
                                .tag(font.postScript)
                        }
                    }
                    .pickerStyle(.inline)
                    .labelsHidden()
                }
            }
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(settings.t(.cancel)) { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(settings.t(.done)) { onDone() }
                }
            }
        }
        .presentationDetents([.medium, .large])
    }

    private var colorRow: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 14) {
                ForEach(Theme.textColors) { tc in
                    let isOn = tc.hex == colorHex
                    Button { colorHex = tc.hex } label: {
                        Circle()
                            .fill(tc.color)
                            .frame(width: 34, height: 34)
                            .overlay(Circle().strokeBorder(.gray.opacity(0.4), lineWidth: 1))
                            .overlay(Circle().strokeBorder(Theme.orange,
                                                           lineWidth: isOn ? 3 : 0).padding(-4))
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.vertical, 6).padding(.horizontal, 2)
        }
    }
}
