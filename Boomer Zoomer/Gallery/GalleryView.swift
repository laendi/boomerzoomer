import SwiftUI
import AVKit

// MARK: - GalleryView

struct GalleryView: View {
    @Environment(GalleryStore.self) private var store
    @Environment(Settings.self) private var settings

    @State private var filterTag: FilterType?
    @State private var selected: StoredPhoto?
    @State private var showSettings = false
    @State private var showSlideshow = false

    /// Adaptive rather than a fixed three: a phone still lands on its
    /// familiar 3-up grid, while a foldable's inner display simply fits
    /// more thumbnails per row — no size-class branch needed.
    private let columns = [GridItem(.adaptive(minimum: 116), spacing: 2)]

    private var visiblePhotos: [StoredPhoto] {
        guard let filterTag else { return store.photos }
        return store.photos.filter { $0.filter == filterTag }
    }

    private var availableTags: [FilterType] {
        var seen = Set<FilterType>()
        return store.photos.compactMap {
            $0.filter != .none && seen.insert($0.filter).inserted ? $0.filter : nil
        }
    }

    var body: some View {
        NavigationStack {
            Group {
                if !store.isLoaded {
                    ProgressView()
                } else if store.photos.isEmpty {
                    emptyState
                } else {
                    grid
                }
            }
            .navigationTitle(settings.t(.galleryTitle))
            .toolbar {
                if slideshowPhotos.count > 1 {
                    ToolbarItem(placement: .topBarLeading) {
                        Button { showSlideshow = true } label: {
                            Label(settings.t(.slideshow),
                                  systemImage: "play.rectangle.on.rectangle")
                        }
                        .accessibilityLabel(settings.t(.slideshow))
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button { showSettings = true } label: {
                        Image(systemName: "gearshape")
                    }
                }
            }
            .fullScreenCover(isPresented: $showSlideshow) {
                SlideshowView(photos: slideshowPhotos) { showSlideshow = false }
            }
            .fullScreenCover(item: $selected) { photo in
                PhotoDetailView(photo: photo)
            }
            .sheet(isPresented: $showSettings) {
                SettingsView()
            }
        }
    }

    /// The slide show runs over what is currently on screen (so a tag filter
    /// carries over), minus videos.
    private var slideshowPhotos: [StoredPhoto] {
        visiblePhotos.filter { !$0.isVideo }
    }

    // MARK: - Grid

    private var grid: some View {
        ScrollView {
            if !availableTags.isEmpty {
                tagBar
            }
            LazyVGrid(columns: columns, spacing: 2) {
                ForEach(visiblePhotos) { photo in
                    ThumbnailCell(photo: photo)
                        .aspectRatio(1, contentMode: .fill)
                        .clipped()
                        .overlay(alignment: .bottomTrailing) {
                            if photo.isVideo {
                                Image(systemName: "play.circle.fill")
                                    .font(.system(size: 18))
                                    .foregroundStyle(.white)
                                    .shadow(radius: 2)
                                    .padding(5)
                            }
                        }
                        .contentShape(Rectangle())
                        .onTapGesture { selected = photo }
                }
            }
        }
    }

    private var tagBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                tagChip(label: settings.t(.all), isActive: filterTag == nil) { filterTag = nil }
                ForEach(availableTags) { tag in
                    tagChip(label: "\(tag.previewEmoji) \(tag.displayName(settings.code))",
                            isActive: filterTag == tag) {
                        filterTag = (filterTag == tag) ? nil : tag
                    }
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
        }
    }

    private func tagChip(label: String, isActive: Bool,
                         action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(label)
                .font(.system(size: 13, weight: .semibold, design: .rounded))
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(Capsule().fill(isActive ? Theme.orange : Color(.systemGray5)))
                .foregroundStyle(isActive ? .white : .primary)
        }
    }

    private var emptyState: some View {
        VStack(spacing: 12) {
            Text("📷")
                .font(.system(size: 56))
            Text(settings.t(.galleryEmptyTitle))
                .font(.headline)
            Text(settings.t(.galleryEmptySubtitle))
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
    }
}

// MARK: - ThumbnailCell

private struct ThumbnailCell: View {
    @Environment(GalleryStore.self) private var store
    let photo: StoredPhoto

    @State private var image: UIImage?

    var body: some View {
        GeometryReader { geo in
            ZStack {
                Color(.systemGray6)
                if let image {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFill()
                        .frame(width: geo.size.width, height: geo.size.height)
                        .clipped()
                }
            }
        }
        .task(id: photo.id) {
            image = await store.thumbnail(for: photo)
        }
    }
}

// MARK: - PhotoDetailView

struct PhotoDetailView: View {
    @Environment(GalleryStore.self) private var store
    @Environment(Settings.self) private var settings
    @Environment(\.dismiss) private var dismiss

    let photo: StoredPhoto

    @State private var image: UIImage?
    @State private var videoPlayer: AVPlayer?
    @State private var shareItem: Any?
    @State private var editing = false
    @State private var confirmDelete = false
    @State private var toast: String?

    private var mediaURL: URL { GalleryStore.mediaURL(for: photo) }

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            if photo.isVideo {
                if let videoPlayer {
                    VideoPlayer(player: videoPlayer)
                        .ignoresSafeArea(edges: .horizontal)
                } else {
                    ProgressView().tint(.white)
                }
            } else if let image {
                Image(uiImage: image).resizable().scaledToFit()
            } else {
                ProgressView().tint(.white)
            }

            VStack {
                topBar
                Spacer()
                if let toast {
                    ToastView(text: toast).padding(.bottom, 90)
                }
                bottomBar
            }
        }
        .sheet(isPresented: Binding(
            get: { shareItem != nil },
            set: { if !$0 { shareItem = nil } }
        )) {
            if let shareItem { ShareSheet(items: [shareItem]) }
        }
        .task {
            if photo.isVideo {
                let player = AVPlayer(url: mediaURL)
                player.actionAtItemEnd = .none
                NotificationCenter.default.addObserver(
                    forName: .AVPlayerItemDidPlayToEndTime,
                    object: player.currentItem, queue: .main) { _ in
                        player.seek(to: .zero); player.play()
                    }
                videoPlayer = player
                player.play()
            } else {
                image = await store.fullImage(for: photo)
            }
        }
        .onDisappear { videoPlayer?.pause() }
        .fullScreenCover(isPresented: $editing) {
            if photo.isVideo {
                VideoEditorView(model: VideoEditorModel(sourceURL: mediaURL,
                                                        initialFilter: .none)) {
                    editing = false
                }
            } else if let image {
                EditorView(model: EditorModel(image: image, initialFilter: .none)) {
                    editing = false
                }
            }
        }
        .confirmationDialog(photo.isVideo ? settings.t(.deleteVideo) : settings.t(.deletePhoto),
                            isPresented: $confirmDelete, titleVisibility: .visible) {
            Button(settings.t(.delete), role: .destructive) {
                store.delete(photo)
                dismiss()
            }
        }
    }

    private var topBar: some View {
        HStack {
            Button { dismiss() } label: {
                Image(systemName: "xmark").cameraControlStyle()
            }
            Spacer()
            if photo.filter != .none {
                Text("\(photo.filter.previewEmoji) \(photo.filter.displayName(settings.code))")
                    .font(.system(size: 13, weight: .semibold, design: .rounded))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(Capsule().fill(.black.opacity(0.55)))
            }
            Spacer()
            Button(role: .destructive) { confirmDelete = true } label: {
                Image(systemName: "trash").cameraControlStyle()
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 8)
    }

    private var bottomBar: some View {
        HStack(spacing: 40) {
            Button {
                if photo.isVideo {
                    shareItem = mediaURL
                } else if let image {
                    shareItem = image
                }
            } label: {
                detailAction("square.and.arrow.up", settings.t(.share))
            }

            Button { editing = true } label: {
                detailAction("slider.horizontal.3", settings.t(.edit))
            }

            Button {
                Task {
                    let ok: Bool
                    if photo.isVideo {
                        ok = await GalleryStore.exportVideoToPhotosLibrary(mediaURL)
                    } else if let image {
                        ok = await GalleryStore.exportToPhotosLibrary(image)
                    } else { ok = false }
                    showToast(ok ? settings.t(.savedToPhotos) : settings.t(.noPhotoAccess))
                }
            } label: {
                detailAction("square.and.arrow.down", settings.t(.toPhotos))
            }
        }
        .padding(.bottom, 28)
        .disabled(!photo.isVideo && image == nil)
    }

    private func detailAction(_ icon: String, _ label: String) -> some View {
        VStack(spacing: 6) {
            Image(systemName: icon).font(.system(size: 20, weight: .semibold))
            Text(label).font(.system(size: 11, weight: .medium, design: .rounded))
        }
        .foregroundStyle(.white)
        .frame(width: 72)
    }

    private func showToast(_ text: String) {
        withAnimation { toast = text }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.8) {
            withAnimation { toast = nil }
        }
    }
}
