import Foundation

struct Post: Codable, Identifiable, Hashable {
    var id: Int { tid }
    let tid: Int
    let url: String
    let forum: String
    let district: String
    let title: String
    let authorDate: String
    let views: Int
    let age: String
    let consumption: String
    let services: String
    let location: String
    let contact: String
    let contactParsed: [String: String]
    let content: String
    let localImages: [String]
    let remoteImages: [String]
    let pinned: Bool
    let scrapedAt: String

    var contactLabel: String {
        if !contact.isEmpty { return contact }
        let order = ["wechat", "qq", "phone", "telegram"]
        for k in order {
            if let v = contactParsed[k] { return v }
        }
        return ""
    }
}

struct ExportEnvelope: Codable {
    let version: Int?
    let exportedAt: String?
    let source: String?
    let count: Int?
    let posts: [Post]
}