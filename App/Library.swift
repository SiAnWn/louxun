import Foundation
import SwiftUI
import ZIPFoundation
import UniformTypeIdentifiers

@MainActor
final class Library: ObservableObject {
    static let shared = Library()

    @Published var posts: [Post] = []
    @Published var importStatus: String = ""
    @Published var isImporting = false

    private(set) var loaded = false

    var storeDir: URL {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        return docs.appendingPathComponent("store", isDirectory: true)
    }
    private var dataURL: URL { storeDir.appendingPathComponent("data.json") }
    private var imagesDir: URL { storeDir.appendingPathComponent("images", isDirectory: true) }

    var forums: [String] {
        var seen = Set<String>()
        var out: [String] = []
        for p in posts where !seen.contains(p.forum) {
            seen.insert(p.forum)
            out.append(p.forum)
        }
        return out.sorted()
    }

    func localImageURL(_ rel: String) -> URL {
        storeDir.appendingPathComponent(rel)
    }

    // MARK: - 载入

    func load() {
        guard !loaded else { return }
        loaded = true
        guard let data = try? Data(contentsOf: dataURL) else { return }
        let dec = JSONDecoder()
        if let env = try? dec.decode(ExportEnvelope.self, from: data) {
            posts = env.posts.sorted { $0.tid > $1.tid }
        } else if let arr = try? dec.decode([Post].self, from: data) {
            posts = arr.sorted { $0.tid > $1.tid }
        }
    }

    private func save() {
        let fm = FileManager.default
        try? fm.createDirectory(at: storeDir, withIntermediateDirectories: true)
        let env = ExportEnvelope(version: 1, exportedAt: ISO8601DateFormatter().string(from: Date()),
                                 source: "louxun local store", count: posts.count,
                                 posts: posts.sorted { $0.tid > $1.tid })
        let enc = JSONEncoder()
        if let data = try? enc.encode(env) {
            try? data.write(to: dataURL, options: .atomic)
        }
    }

    // MARK: - 导入 zip

    func importZip(url: URL) {
        isImporting = true
        importStatus = "解压中…"
        let secured = url.startAccessingSecurityScopedResource()
        defer { if secured { url.stopAccessingSecurityScopedResource() } }

        let fm = FileManager.default
        let tmp = fm.temporaryDirectory.appendingPathComponent("louxun-import-\(UUID().uuidString)")
        defer { try? fm.removeItem(at: tmp) }

        do {
            try fm.createDirectory(at: tmp, withIntermediateDirectories: true)
            try FileManager.default.unzipItem(at: url, to: tmp)

            let dataJSON = tmp.appendingPathComponent("data.json")
            guard let data = try? Data(contentsOf: dataJSON) else {
                importStatus = "❌ zip 里找不到 data.json"
                isImporting = false
                return
            }
            let dec = JSONDecoder()
            guard let env = try? dec.decode(ExportEnvelope.self, from: data) else {
                importStatus = "❌ data.json 解析失败"
                isImporting = false
                return
            }

            importStatus = "导入 \(env.posts.count) 条…"
            try fm.createDirectory(at: imagesDir, withIntermediateDirectories: true)

            var byTid: [Int: Post] = [:]
            for p in posts { byTid[p.tid] = p }

            var added = 0, updated = 0
            for var p in env.posts {
                // 拷贝图片到本库
                var fixedLocal: [String] = []
                for rel in p.localImages {
                    let src = tmp.appendingPathComponent(rel)
                    let dst = imagesDir.appendingPathComponent("\(p.tid)").appendingPathComponent((rel as NSString).lastPathComponent)
                    if fm.fileExists(atPath: src.path) {
                        try? fm.createDirectory(at: dst.deletingLastPathComponent(), withIntermediateDirectories: true)
                        try? fm.removeItem(at: dst)
                        try? fm.copyItem(at: src, to: dst)
                        fixedLocal.append("images/\(p.tid)/\(dst.lastPathComponent)")
                    }
                }
                if !fixedLocal.isEmpty { p.localImages = fixedLocal }

                if byTid[p.tid] == nil { added += 1 } else { updated += 1 }
                byTid[p.tid] = p
            }
            posts = Array(byTid.values).sorted { $0.tid > $1.tid }
            save()
            importStatus = "✅ 完成：新增 \(added) 条，更新 \(updated) 条，共 \(posts.count) 条"
        } catch {
            importStatus = "❌ 导入失败：\(error.localizedDescription)"
        }
        isImporting = false
    }

    // MARK: - 删除单条

    func delete(_ post: Post) {
        posts.removeAll { $0.tid == post.tid }
        try? FileManager.default.removeItem(at: imagesDir.appendingPathComponent("\(post.tid)"))
        save()
    }
}