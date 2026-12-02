import SwiftUI

@main
struct BoomerZoomerApp: App {
    @State private var galleryStore = GalleryStore()
    @State private var settings = Settings()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(galleryStore)
                .environment(settings)
        }
    }
}

// MARK: - RootView

struct RootView: View {
    @Environment(Settings.self) private var settings
    @Environment(\.scenePhase) private var scenePhase
    @AppStorage("onboardingComplete") private var onboardingComplete = false

    var body: some View {
        TabView {
            CameraView()
                .tabItem { Label(settings.t(.tabCamera), systemImage: "camera.fill") }

            GalleryView()
                .tabItem { Label(settings.t(.tabGallery), systemImage: "photo.on.rectangle.angled") }
        }
        .tint(Theme.orange)
        // Re-render the whole tree when the language changes.
        .id(settings.code)
        .fullScreenCover(isPresented: Binding(
            get: { !onboardingComplete },
            set: { if !$0 { onboardingComplete = true } }
        )) {
            OnboardingView { onboardingComplete = true }
        }
        // Winter edition icon: switch on/off by date, but never interrupt
        // the onboarding with the system's icon-change notice.
        .onChange(of: scenePhase, initial: true) {
            if scenePhase == .active, onboardingComplete { SeasonalIcon.applyIfNeeded() }
        }
        .onChange(of: onboardingComplete) {
            if onboardingComplete { SeasonalIcon.applyIfNeeded() }
        }
    }
}

// MARK: - SettingsView

struct SettingsView: View {
    @Environment(Settings.self) private var settings
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        @Bindable var settings = settings
        NavigationStack {
            Form {
                Section(settings.t(.language)) {
                    Picker(settings.t(.language), selection: $settings.language) {
                        ForEach(AppLanguage.allCases) { lang in
                            Text(lang.displayName(settings.code)).tag(lang)
                        }
                    }
                    .pickerStyle(.inline)
                    .labelsHidden()
                }
            }
            .navigationTitle(settings.t(.settings))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(settings.t(.done)) { dismiss() }
                }
            }
        }
        .presentationDetents([.medium])
    }
}
