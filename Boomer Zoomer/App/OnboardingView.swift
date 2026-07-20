import SwiftUI
import AVFoundation

// MARK: - OnboardingView
// One screen: explain the joke, ask for camera access, go.

struct OnboardingView: View {
    @Environment(Settings.self) private var settings
    let onComplete: () -> Void

    @State private var requesting = false
    @State private var cameraDenied = false

    var body: some View {
        ZStack {
            LinearGradient(colors: [Theme.darkBrown, Theme.orange],
                           startPoint: .topLeading,
                           endPoint: .bottomTrailing)
                .ignoresSafeArea()

            VStack(spacing: 28) {
                Spacer()

                ZStack {
                    Circle()
                        .fill(.white.opacity(0.12))
                        .frame(width: 120, height: 120)
                    Text("📷⚡️")
                        .font(.system(size: 56))
                }

                VStack(spacing: 8) {
                    Text("BoomerZoomer")
                        .font(.system(size: 36, weight: .black, design: .rounded))
                        .foregroundStyle(.white)

                    Text(settings.t(.onbTagline))
                        .font(.system(size: 17, weight: .medium, design: .rounded))
                        .foregroundStyle(.white.opacity(0.85))
                        .multilineTextAlignment(.center)
                }

                VStack(alignment: .leading, spacing: 12) {
                    featureRow(icon: "camera.fill",     text: settings.t(.onbFeature1))
                    featureRow(icon: "sparkles",        text: settings.t(.onbFeature2))
                    featureRow(icon: "text.quote",      text: settings.t(.onbFeature3))
                    featureRow(icon: "square.and.arrow.up", text: settings.t(.onbFeature4))
                }
                .padding(.horizontal, 32)

                Spacer()

                if requesting {
                    ProgressView().tint(.white)
                } else {
                    Button(action: requestCameraAccess) {
                        Text(cameraDenied ? settings.t(.onbContinueAnyway) : settings.t(.onbStart))
                            .font(.headline)
                            .foregroundStyle(Theme.darkBrown)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 16)
                            .background(RoundedRectangle(cornerRadius: 16).fill(.white))
                    }
                    .padding(.horizontal, 32)
                }

                if cameraDenied {
                    Button(settings.t(.onbAllowInSettings)) {
                        if let url = URL(string: UIApplication.openSettingsURLString) {
                            UIApplication.shared.open(url)
                        }
                    }
                    .font(.subheadline)
                    .foregroundStyle(.white.opacity(0.85))
                }

                Spacer(minLength: 40)
            }
        }
    }

    private func featureRow(icon: String, text: String) -> some View {
        HStack(spacing: 14) {
            Image(systemName: icon)
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(.white)
                .frame(width: 28)
            Text(text)
                .font(.system(size: 15, design: .rounded))
                .foregroundStyle(.white.opacity(0.9))
        }
    }

    private func requestCameraAccess() {
        // Second tap after a denial: just continue into the app.
        if cameraDenied {
            onComplete()
            return
        }
        requesting = true
        AVCaptureDevice.requestAccess(for: .video) { granted in
            DispatchQueue.main.async {
                requesting = false
                if granted {
                    onComplete()
                } else {
                    cameraDenied = true
                }
            }
        }
    }
}

#Preview {
    OnboardingView {}
        .environment(Settings())
}
