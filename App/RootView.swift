import SwiftUI
import UIKit
import UniformTypeIdentifiers

// MARK: - 缩略图（降采样加载，防卡顿）

struct ThumbImage: View {
    let url: URL
    let width: CGFloat
    let height: CGFloat
    @State private var image: UIImage?

    var body: some View {
        Group {
            if let image {
                Image(uiImage: image).resizable().aspectRatio(contentMode: .fill)
            } else {
                RoundedRectangle(cornerRadius: 6).fill(Color.gray.opacity(0.15))
                    .overlay(Image(systemName: "photo").foregroundStyle(.gray.opacity(0.4)))
            }
        }
        .frame(width: width, height: height)
        .clipShape(RoundedRectangle(cornerRadius: 6))
        .task(id: url) {
            let u = url
            let w = width * 2
            let h = height * 2
            let loaded = await withCheckedContinuation { (c: CheckedContinuation<UIImage?, Never>) in
                DispatchQueue.global(qos: .userInitiated).async {
                    c.resume(returning: ThumbnailLoader.load(u, maxPixel: max(w, h)))
                }
            }
            image = loaded
        }
    }
}

enum ThumbnailLoader {
    static func load(_ url: URL, maxPixel: CGFloat) -> UIImage? {
        guard let src = CGImageSourceCreateWithURL(url as CFURL, nil) else { return nil }
        let opts: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: Int(maxPixel),
        ]
        guard let cg = CGImageSourceCreateThumbnailAtIndex(src, 0, opts as CFDictionary) else { return nil }
        return UIImage(cgImage: cg)
    }
}

struct RemoteThumb: View {
    let urlString: String
    let width: CGFloat
    let height: CGFloat

    var body: some View {
        AsyncImage(url: URL(string: urlString)) { phase in
            switch phase {
            case .success(let img):
                img.resizable().aspectRatio(contentMode: .fill)
            default:
                RoundedRectangle(cornerRadius: 6).fill(Color.gray.opacity(0.15))
            }
        }
        .frame(width: width, height: height)
        .clipShape(RoundedRectangle(cornerRadius: 6))
    }
}

// MARK: - 列表页

struct RootView: View {
    @EnvironmentObject var library: Library
    @State private var query = ""
    @State private var forumFilter: String? = nil
    @State private var showImporter = false
    @State private var showStatus = false

    private var filtered: [Post] {
        var out = library.posts
        if let f = forumFilter { out = out.filter { $0.forum == f } }
        let q = query.trimmingCharacters(in: .whitespaces)
        if !q.isEmpty {
            out = out.filter {
                $0.title.contains(q) || $0.content.contains(q) || $0.contact.contains(q)
                    || $0.district.contains(q) || $0.services.contains(q) || $0.location.contains(q)
            }
        }
        return out
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                if !library.forums.isEmpty {
                    forumChips
                }
                List(filtered) { post in
                    NavigationLink(value: post) {
                        PostRow(post: post)
                    }
                }
                .listStyle(.plain)
            }
            .navigationTitle("楼讯")
            .navigationDestination(for: Post.self) { post in
                DetailView(post: post)
            }
            .searchable(text: $query, prompt: "搜标题/联系/地区/内容")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        showImporter = true
                    } label: {
                        Image(systemName: "square.and.arrow.down")
                    }
                }
            }
            .fileImporter(
                isPresented: $showImporter,
                allowedContentTypes: [.zip],
                allowsMultipleSelection: false
            ) { result in
                if case .success(let urls) = result, let url = urls.first {
                    showStatus = true
                    library.importZip(url: url)
                }
            }
            .sheet(isPresented: $showStatus) {
                VStack(spacing: 16) {
                    Text(library.importStatus)
                        .multilineTextAlignment(.center)
                        .padding()
                    Button("关闭") { showStatus = false }
                        .buttonStyle(.borderedProminent)
                }
                .padding()
            }
            .overlay {
                if library.posts.isEmpty && !library.isImporting {
                    EmptyLibraryView()
                }
            }
        }
    }

    private var forumChips: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                chip(label: "全部", active: forumFilter == nil) { forumFilter = nil }
                ForEach(library.forums, id: \.self) { f in
                    chip(label: f, active: forumFilter == f) {
                        forumFilter = (forumFilter == f) ? nil : f
                    }
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
        }
        .background(Color(.secondarySystemGroupedBackground))
    }

    private func chip(label: String, active: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(label)
                .font(.subheadline)
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(active ? Color.accentColor : Color.gray.opacity(0.15), in: Capsule())
                .foregroundStyle(active ? .white : .primary)
        }
        .buttonStyle(.plain)
    }
}

struct PostRow: View {
    let post: Post

    var body: some View {
        HStack(spacing: 10) {
            thumb
            VStack(alignment: .leading, spacing: 4) {
                Text(post.title)
                    .font(.subheadline.weight(.medium))
                    .lineLimit(2)
                Text(meta)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                if !post.contactLabel.isEmpty {
                    Text(post.contactLabel)
                        .font(.caption)
                        .foregroundStyle(.orange)
                        .lineLimit(1)
                }
            }
            Spacer(minLength: 0)
        }
        .padding(.vertical, 4)
    }

    @ViewBuilder
    private var thumb: some View {
        if let first = post.localImages.first {
            ThumbImage(url: Library.shared.localImageURL(first), width: 56, height: 72)
        } else if let firstRemote = post.remoteImages.first {
            RemoteThumb(urlString: firstRemote, width: 56, height: 72)
        } else {
            RoundedRectangle(cornerRadius: 6)
                .fill(Color.gray.opacity(0.15))
                .frame(width: 56, height: 72)
                .overlay(Image(systemName: "person.text.rectangle").foregroundStyle(.gray.opacity(0.4)))
        }
    }

    private var meta: String {
        var parts = [post.forum]
        if !post.district.isEmpty { parts.append(post.district) }
        if !post.authorDate.isEmpty { parts.append(post.authorDate) }
        if post.views > 0 { parts.append("\(post.views)阅") }
        return parts.joined(separator: " · ")
    }
}

struct EmptyLibraryView: View {
    var body: some View {
        VStack(spacing: 12) {
            Image(systemName: "tray")
                .font(.system(size: 44))
                .foregroundStyle(.secondary)
            Text("库是空的")
                .font(.headline)
            Text("点右上角 ↓ 导入 PC 导出的 zip 数据包")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .padding()
        .allowsHitTesting(false)
    }
}