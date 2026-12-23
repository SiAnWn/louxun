import SwiftUI
import UIKit
import UniformTypeIdentifiers

// MARK: - 缩略图（从 db blob 降采样，后台线程）

struct DBThumb: View {
    let dbPath: String
    let tid: Int
    let idx: Int
    let width: CGFloat
    let height: CGFloat
    var rim = true
    @State private var image: UIImage?

    var body: some View {
        Group {
            if let image {
                Image(uiImage: image).resizable().aspectRatio(contentMode: .fill)
            } else {
                RoundedRectangle(cornerRadius: 6).fill(Theme.panel)
            }
        }
        .frame(width: width, height: height)
        .clipShape(RoundedRectangle(cornerRadius: 6))
        .overlay(
            RoundedRectangle(cornerRadius: 6)
                .stroke(rim ? Theme.neon.opacity(0.45) : Theme.hairline, lineWidth: 1)
        )
        .shadow(color: rim ? Theme.neon.opacity(0.35) : .clear, radius: rim ? 4 : 0)
        .task(id: "\(tid)-\(idx)") {
            let p = dbPath, t = tid, i = idx
            let w = width * 2, h = height * 2
            let loaded = await withCheckedContinuation { (c: CheckedContinuation<UIImage?, Never>) in
                DispatchQueue.global(qos: .userInitiated).async {
                    c.resume(returning: SQ.thumbnail(p, tid: t, idx: i, maxPixel: max(w, h)))
                }
            }
            image = loaded
        }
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
                RoundedRectangle(cornerRadius: 6).fill(Theme.panel)
            }
        }
        .frame(width: width, height: height)
        .clipShape(RoundedRectangle(cornerRadius: 6))
        .overlay(RoundedRectangle(cornerRadius: 6).stroke(Theme.hairline, lineWidth: 1))
    }
}

// MARK: - 列表页

struct RootView: View {
    @EnvironmentObject var library: Library
    @State private var query = ""
    @State private var forumFilter: String? = nil
    @State private var cityFilter: String? = nil
    @State private var showImporter = false
    @State private var showStatus = false

    private var filtered: [Post] {
        var out = library.posts
        if let f = forumFilter { out = out.filter { $0.forum == f } }
        if let c = cityFilter { out = out.filter { $0.district == c } }
        let q = query.trimmingCharacters(in: .whitespaces)
        if !q.isEmpty {
            out = out.filter {
                $0.title.contains(q) || $0.content.contains(q) || $0.contact.contains(q)
                    || $0.district.contains(q) || $0.services.contains(q) || $0.location.contains(q)
            }
        }
        return out
    }

    private var cities: [String] {
        guard let f = forumFilter else { return [] }
        var seen = Set<String>()
        var out: [String] = []
        for p in library.posts where p.forum == f && !p.district.isEmpty && !seen.contains(p.district) {
            seen.insert(p.district)
            out.append(p.district)
        }
        return out
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                forumChips
                if forumFilter != nil && !cities.isEmpty {
                    cityChips
                }
                List {
                    ForEach(filtered) { post in
                        NavigationLink(value: post) {
                            PostRow(post: post, dbPath: library.dbPath)
                        }
                        .listRowBackground(Color.clear)
                        .listRowSeparator(.hidden)
                        .listRowInsets(EdgeInsets(top: 5, leading: 14, bottom: 5, trailing: 14))
                    }
                }
                .listStyle(.plain)
                .scrollContentBackground(.hidden)
            }
            .background(Theme.bg.ignoresSafeArea())
            .navigationTitle("楼讯")
            .navigationDestination(for: Post.self) { post in
                DetailView(post: post)
            }
            .searchable(text: $query, prompt: "搜帖子、区县、联系方式…")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        showImporter = true
                    } label: {
                        Image(systemName: "square.and.arrow.down")
                            .foregroundStyle(Theme.neon)
                    }
                }
            }
            .fileImporter(
                isPresented: $showImporter,
                allowedContentTypes: [
                    UTType(filenameExtension: "db") ?? .data,
                    UTType(filenameExtension: "sqlite3") ?? .data,
                ],
                allowsMultipleSelection: false
            ) { result in
                if case .success(let urls) = result, let url = urls.first {
                    showStatus = true
                    library.importDb(url: url)
                }
            }
            .sheet(isPresented: $showStatus) {
                VStack(spacing: 16) {
                    Text(library.importStatus)
                        .multilineTextAlignment(.center)
                        .padding()
                        .foregroundStyle(.white)
                    Button("关闭") { showStatus = false }
                        .buttonStyle(.borderedProminent)
                        .tint(Theme.neon)
                }
                .padding()
                .background(Theme.bg)
            }
            .overlay {
                if library.posts.isEmpty && !library.isImporting {
                    EmptyLibraryView()
                }
            }
        }
        .toolbarBackground(Theme.bg, for: .navigationBar)
        .toolbarBackground(.visible, for: .navigationBar)
    }

    private var forumChips: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                LampChip(label: "全部", active: forumFilter == nil) {
                    forumFilter = nil
                    cityFilter = nil
                }
                ForEach(library.forums, id: \.self) { f in
                    LampChip(label: f, active: forumFilter == f) {
                        forumFilter = (forumFilter == f) ? nil : f
                        cityFilter = nil
                    }
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
        }
    }

    private var cityChips: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                LampChip(label: "全部城市", active: cityFilter == nil) { cityFilter = nil }
                ForEach(cities, id: \.self) { c in
                    LampChip(label: c, active: cityFilter == c) {
                        cityFilter = (cityFilter == c) ? nil : c
                    }
                }
            }
            .padding(.horizontal, 14)
            .padding(.bottom, 8)
        }
    }
}

struct PostRow: View {
    let post: Post
    let dbPath: String

    var body: some View {
        HStack(spacing: 12) {
            thumb
            VStack(alignment: .leading, spacing: 6) {
                Text(post.title)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(.white)
                    .lineLimit(2)
                Text(meta)
                    .font(.system(size: 12))
                    .foregroundStyle(Theme.meta)
                    .lineLimit(1)
                if post.contactLabel.isEmpty {
                    NeonTicket(text: "未留联系方式", dim: true)
                } else {
                    NeonTicket(text: post.contactLabel)
                }
            }
            Spacer(minLength: 0)
        }
        .padding(10)
        .background(Theme.panel, in: RoundedRectangle(cornerRadius: 14))
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(Theme.hairline, lineWidth: 1))
    }

    @ViewBuilder
    private var thumb: some View {
        if post.imageCount > 0 {
            DBThumb(dbPath: dbPath, tid: post.tid, idx: 0, width: 60, height: 76)
        } else if let firstRemote = post.remoteImages.first {
            RemoteThumb(urlString: firstRemote, width: 60, height: 76)
        } else {
            RoundedRectangle(cornerRadius: 6)
                .fill(Theme.panel)
                .frame(width: 60, height: 76)
                .overlay(RoundedRectangle(cornerRadius: 6).stroke(Theme.hairline, lineWidth: 1))
        }
    }

    private var meta: String {
        var parts = [post.forum]
        if !post.district.isEmpty { parts.append(post.district) }
        if !post.authorDate.isEmpty { parts.append(post.authorDate) }
        if post.views > 0 { parts.append("阅读 \(post.views)") }
        return parts.joined(separator: " · ")
    }
}

struct EmptyLibraryView: View {
    var body: some View {
        VStack(spacing: 12) {
            Image(systemName: "tray")
                .font(.system(size: 44))
                .foregroundStyle(Theme.meta)
            Text("巷子还黑着")
                .font(.headline)
                .foregroundStyle(.white)
            Text("点右上角 ↓ 导入 PC 导出的 .db 数据包")
                .font(.subheadline)
                .foregroundStyle(Theme.meta)
                .multilineTextAlignment(.center)
        }
        .padding()
        .allowsHitTesting(false)
    }
}