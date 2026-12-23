import SwiftUI
import UIKit

struct DetailView: View {
    @EnvironmentObject var library: Library
    let post: Post
    @State private var viewerIndex: Int? = nil
    @State private var copiedKey: String? = nil
    @State private var confirmDelete = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                header
                if hasInfo { infoCard }
                if !post.contact.isEmpty || !post.contactParsed.isEmpty { contactCard }
                if post.imageCount > 0 || !post.remoteImages.isEmpty { gallery }
                if !post.content.isEmpty { contentCard }
                footer
            }
            .padding(14)
        }
        .background(Theme.bg.ignoresSafeArea())
        .navigationTitle("帖子详情")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button(role: .destructive) { confirmDelete = true } label: {
                    Image(systemName: "trash")
                        .foregroundStyle(Theme.neon)
                }
            }
        }
        .confirmationDialog("删除这条信息？", isPresented: $confirmDelete, titleVisibility: .visible) {
            Button("删除", role: .destructive) {
                library.delete(post)
            }
        }
        .fullScreenCover(item: viewerIndexItem) { idx in
            GalleryViewer(post: post, startIndex: idx.id)
        }
    }

    // MARK: 组件

    private var viewerIndexItem: Binding<ViewerIndex?> {
        Binding(
            get: { viewerIndex.map { ViewerIndex(id: $0) } },
            set: { viewerIndex = $0?.id }
        )
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(post.title)
                .font(.system(size: 20, weight: .bold))
                .foregroundStyle(.white)
            HStack(spacing: 6) {
                lampTag(post.forum)
                if !post.district.isEmpty { lampTag(post.district) }
                if !post.authorDate.isEmpty {
                    Text(post.authorDate).font(.system(size: 12)).foregroundStyle(Theme.meta)
                }
                if post.views > 0 {
                    Text("阅读 \(post.views)").font(.system(size: 12)).foregroundStyle(Theme.meta)
                }
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.panel, in: RoundedRectangle(cornerRadius: 14))
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(Theme.hairline, lineWidth: 1))
    }

    private func lampTag(_ s: String) -> some View {
        Text(s)
            .font(.system(size: 12))
            .padding(.horizontal, 9)
            .padding(.vertical, 4)
            .background(Capsule().stroke(Theme.neon.opacity(0.7), lineWidth: 1))
            .foregroundStyle(Theme.neon)
            .shadow(color: Theme.neon.opacity(0.4), radius: 4)
    }

    private var hasInfo: Bool {
        !post.age.isEmpty || !post.consumption.isEmpty || !post.services.isEmpty || !post.location.isEmpty
    }

    private var infoCard: some View {
        PanelCard(title: "登记栏") {
            if !post.age.isEmpty { infoRow("年龄", post.age) }
            if !post.consumption.isEmpty { infoRow("消费", post.consumption) }
            if !post.services.isEmpty { infoRow("项目", post.services) }
            if !post.location.isEmpty { infoRow("位置", post.location) }
        }
    }

    private func infoRow(_ label: String, _ value: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Text(label)
                .font(.system(size: 14))
                .foregroundStyle(Theme.meta)
                .frame(width: 44, alignment: .leading)
            Text(value)
                .font(.system(size: 14))
                .foregroundStyle(Theme.body)
                .textSelection(.enabled)
            Spacer(minLength: 0)
        }
    }

    private var contactCard: some View {
        PanelCard(title: "联系票条") {
            let order: [(String, String)] = [
                ("wechat", "微信"), ("qq", "QQ"), ("phone", "电话"), ("telegram", "TG"),
            ]
            ForEach(order, id: \.0) { key, label in
                if let v = post.contactParsed[key] {
                    Button {
                        UIPasteboard.general.string = v
                        copiedKey = key
                    } label: {
                        HStack(spacing: 10) {
                            NeonTicket(text: "\(label) \(v)")
                            if copiedKey == key {
                                Image(systemName: "checkmark.circle.fill")
                                    .font(.system(size: 14))
                                    .foregroundStyle(Theme.cyan)
                            } else {
                                Image(systemName: "doc.on.doc")
                                    .font(.system(size: 14))
                                    .foregroundStyle(Theme.meta)
                            }
                        }
                    }
                    .buttonStyle(.plain)
                }
            }
            if !post.contact.isEmpty {
                Text(post.contact)
                    .font(.system(size: 12))
                    .foregroundStyle(Theme.meta)
                    .textSelection(.enabled)
                    .padding(.top, 2)
            }
        }
    }

    private var gallery: some View {
        PanelCard(title: "照片") {
            if post.imageCount > 0 {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 100), spacing: 8)], spacing: 8) {
                    ForEach(0..<post.imageCount, id: \.self) { i in
                        DBThumb(dbPath: library.dbPath, tid: post.tid, idx: i, width: 100, height: 130, rim: false)
                            .onTapGesture { viewerIndex = i }
                    }
                }
            } else {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 100), spacing: 8)], spacing: 8) {
                    ForEach(Array(post.remoteImages.enumerated()), id: \.offset) { idx, url in
                        RemoteThumb(urlString: url, width: 100, height: 130)
                            .onTapGesture { viewerIndex = idx }
                    }
                }
            }
        }
    }

    private var contentCard: some View {
        PanelCard(title: "正文") {
            Text(post.content)
                .font(.system(size: 14))
                .foregroundStyle(Theme.body)
                .textSelection(.enabled)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private var footer: some View {
        VStack(spacing: 8) {
            if let url = URL(string: post.url) {
                Link(destination: url) {
                    HStack(spacing: 4) {
                        Text("查看原帖")
                        Image(systemName: "arrow.up.right")
                    }
                    .font(.system(size: 14))
                    .foregroundStyle(Theme.cyan)
                    .shadow(color: Theme.cyan.opacity(0.5), radius: 5)
                }
            }
            Text("编号 \(post.tid) · 抓取于 \(post.scrapedAt)")
                .font(.system(size: 11))
                .foregroundStyle(Theme.meta.opacity(0.7))
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 6)
    }
}

// MARK: - 大图查看

struct ViewerIndex: Identifiable {
    let id: Int
}

struct DBFullImage: View {
    let dbPath: String
    let tid: Int
    let idx: Int
    let width: CGFloat
    let height: CGFloat
    @State private var image: UIImage?

    var body: some View {
        Group {
            if let image {
                Image(uiImage: image).resizable().aspectRatio(contentMode: .fit)
            } else {
                ProgressView().tint(.white)
            }
        }
        .frame(width: width, height: height)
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

struct GalleryViewer: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject var library: Library
    let post: Post
    let startIndex: Int
    @State private var page: Int

    init(post: Post, startIndex: Int) {
        self.post = post
        self.startIndex = startIndex
        _page = State(initialValue: startIndex)
    }

    private var totalCount: Int {
        post.imageCount > 0 ? post.imageCount : post.remoteImages.count
    }

    var body: some View {
        ZStack(alignment: .topTrailing) {
            Color.black.ignoresSafeArea()
            TabView(selection: $page) {
                ForEach(0..<max(totalCount, 1), id: \.self) { idx in
                    pageView(idx).tag(idx)
                }
            }
            .tabViewStyle(.page)
            VStack {
                HStack {
                    Button {
                        dismiss()
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.title)
                            .foregroundStyle(.white.opacity(0.85))
                    }
                    Spacer()
                    Text("\(page + 1) / \(totalCount)")
                        .font(.caption)
                        .foregroundStyle(.white.opacity(0.7))
                }
                .padding()
                Spacer()
            }
        }
    }

    @ViewBuilder
    private func pageView(_ idx: Int) -> some View {
        if post.imageCount > 0 {
            DBFullImage(dbPath: library.dbPath, tid: post.tid, idx: idx,
                        width: UIScreen.main.bounds.width,
                        height: UIScreen.main.bounds.height * 0.85)
        } else if idx < post.remoteImages.count {
            RemoteThumb(urlString: post.remoteImages[idx],
                        width: UIScreen.main.bounds.width,
                        height: UIScreen.main.bounds.height * 0.85)
        } else {
            Color.clear
        }
    }
}