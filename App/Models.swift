import Foundation

struct Post: Hashable, Identifiable {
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
    let remoteImages: [String]
    let pinned: Bool
    let scrapedAt: String
    var imageCount: Int = 0

    var id: Int { tid }

    var contactLabel: String {
        if !contact.isEmpty { return contact }
        let order = ["wechat", "qq", "phone", "telegram"]
        for k in order {
            if let v = contactParsed[k] { return v }
        }
        return ""
    }
}