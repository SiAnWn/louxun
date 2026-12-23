import Foundation
import SwiftUI
import SQLite3

// MARK: - SQLite 读取助手（同步，供后台线程调用）

enum SQ {
    static func openRead(_ path: String) -> OpaquePointer? {
        var db: OpaquePointer?
        guard sqlite3_open_v2(path, &db, SQLITE_OPEN_READONLY, nil) == SQLITE_OK else {
            sqlite3_close(db)
            return nil
        }
        return db
    }

    static func text(_ st: OpaquePointer?, _ i: Int32) -> String {
        guard let c = sqlite3_column_text(st, i) else { return "" }
        return String(cString: c)
    }

    static func int(_ st: OpaquePointer?, _ i: Int32) -> Int {
        Int(sqlite3_column_int64(st, i))
    }

    /// 从 images 表取 blob 并降采样成 UIImage（后台线程用）
    static func thumbnail(_ path: String, tid: Int, idx: Int, maxPixel: CGFloat) -> UIImage? {
        guard let db = openRead(path) else { return nil }
        defer { sqlite3_close(db) }
        var st: OpaquePointer?
        let sql = "SELECT data FROM images WHERE tid=? AND idx=?"
        guard sqlite3_prepare_v2(db, sql, -1, &st, nil) == SQLITE_OK else { return nil }
        defer { sqlite3_finalize(st) }
        sqlite3_bind_int(st, 1, Int32(tid))
        sqlite3_bind_int(st, 2, Int32(idx))
        guard sqlite3_step(st) == SQLITE_ROW,
              let blob = sqlite3_column_blob(st, 0) else { return nil }
        let len = Int(sqlite3_column_bytes(st, 0))
        let data = Data(bytes: blob, count: len)
        guard let src = CGImageSourceCreateWithData(data as CFData, nil) else { return nil }
        let opts: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: Int(maxPixel),
        ]
        guard let cg = CGImageSourceCreateThumbnailAtIndex(src, 0, opts as CFDictionary) else { return nil }
        return UIImage(cgImage: cg)
    }
}

// MARK: - 库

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
    var dbURL: URL { storeDir.appendingPathComponent("louxun.db") }
    var dbPath: String { dbURL.path }

    var forums: [String] {
        var seen = Set<String>()
        var out: [String] = []
        for p in posts where !seen.contains(p.forum) {
            seen.insert(p.forum)
            out.append(p.forum)
        }
        return out.sorted()
    }

    // MARK: 载入

    func load() {
        loaded = true
        reload()
    }

    func reload() {
        guard let db = SQ.openRead(dbPath) else { posts = []; return }
        defer { sqlite3_close(db) }

        var counts: [Int: Int] = [:]
        var st: OpaquePointer?
        if sqlite3_prepare_v2(db, "SELECT tid, COUNT(*) FROM images GROUP BY tid", -1, &st, nil) == SQLITE_OK {
            while sqlite3_step(st) == SQLITE_ROW {
                counts[SQ.int(st, 0)] = SQ.int(st, 1)
            }
            sqlite3_finalize(st)
        }

        let sql = """
        SELECT tid,url,forum,district,title,author_date,views,age,consumption,services,\
        location,contact,contact_json,content,remote_images,pinned,scraped_at \
        FROM posts ORDER BY tid DESC
        """
        var out: [Post] = []
        if sqlite3_prepare_v2(db, sql, -1, &st, nil) == SQLITE_OK {
            while sqlite3_step(st) == SQLITE_ROW {
                var cj: [String: String] = [:]
                let cjText = SQ.text(st, 12)
                if let d = cjText.data(using: .utf8),
                   let obj = try? JSONSerialization.jsonObject(with: d) as? [String: Any] {
                    for (k, v) in obj { if let s = v as? String { cj[k] = s } }
                }
                var rem: [String] = []
                let remText = SQ.text(st, 14)
                if let d = remText.data(using: .utf8),
                   let arr = try? JSONSerialization.jsonObject(with: d) as? [Any] {
                    rem = arr.compactMap { $0 as? String }
                }
                var p = Post(
                    tid: SQ.int(st, 0), url: SQ.text(st, 1), forum: SQ.text(st, 2),
                    district: SQ.text(st, 3), title: SQ.text(st, 4),
                    authorDate: SQ.text(st, 5), views: SQ.int(st, 6),
                    age: SQ.text(st, 7), consumption: SQ.text(st, 8),
                    services: SQ.text(st, 9), location: SQ.text(st, 10),
                    contact: SQ.text(st, 11), contactParsed: cj,
                    content: SQ.text(st, 13), remoteImages: rem,
                    pinned: SQ.int(st, 15) != 0, scrapedAt: SQ.text(st, 16))
                p.imageCount = counts[p.tid] ?? 0
                out.append(p)
            }
            sqlite3_finalize(st)
        }
        posts = out
    }

    // MARK: 导入 .db

    func importDb(url: URL) {
        isImporting = true
        importStatus = "导入中…"
        let secured = url.startAccessingSecurityScopedResource()
        defer { if secured { url.stopAccessingSecurityScopedResource() } }
        let fm = FileManager.default
        do {
            try fm.createDirectory(at: storeDir, withIntermediateDirectories: true)
            if fm.fileExists(atPath: dbPath) {
                try fm.removeItem(at: dbURL)
            }
            try fm.copyItem(at: url, to: dbURL)
            reload()
            importStatus = "✅ 导入完成，共 \(posts.count) 条"
        } catch {
            importStatus = "❌ 导入失败：\(error.localizedDescription)"
        }
        isImporting = false
    }

    // MARK: 删除单条

    func delete(_ post: Post) {
        var db: OpaquePointer?
        guard sqlite3_open_v2(dbPath, &db, SQLITE_OPEN_READWRITE, nil) == SQLITE_OK else { return }
        defer { sqlite3_close(db) }
        var st: OpaquePointer?
        if sqlite3_prepare_v2(db, "DELETE FROM posts WHERE tid=?", -1, &st, nil) == SQLITE_OK {
            sqlite3_bind_int(st, 1, Int32(post.tid))
            sqlite3_step(st)
            sqlite3_finalize(st)
        }
        if sqlite3_prepare_v2(db, "DELETE FROM images WHERE tid=?", -1, &st, nil) == SQLITE_OK {
            sqlite3_bind_int(st, 1, Int32(post.tid))
            sqlite3_step(st)
            sqlite3_finalize(st)
        }
        reload()
    }
}