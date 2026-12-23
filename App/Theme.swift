import SwiftUI

// MARK: - 夜巷招牌主题（方向二定稿）

enum Theme {
    static let bg = Color(red: 0.043, green: 0.051, blue: 0.063)        // #0B0D10 巷子地面
    static let panel = Color(red: 0.075, green: 0.086, blue: 0.106)     // #13161B 招牌面板
    static let hairline = Color.white.opacity(0.09)
    static let neon = Color(red: 1.0, green: 0.302, blue: 0.427)        // #FF4D6D 玫红招牌
    static let cyan = Color(red: 0.224, green: 0.816, blue: 1.0)        // #39D0FF 巷尾青光
    static let meta = Color(red: 0.541, green: 0.561, blue: 0.596)      // #8A8F98
    static let body = Color.white.opacity(0.88)
}

// MARK: - 招牌面板卡

struct PanelCard<Content: View>: View {
    var title: String? = nil
    @ViewBuilder var content: () -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if let title {
                Text(title)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(.white)
            }
            content()
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.panel, in: RoundedRectangle(cornerRadius: 14))
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(Theme.hairline, lineWidth: 1))
    }
}

// MARK: - 发光票条（联系方式）

struct NeonTicket: View {
    let text: String
    var dim = false

    var body: some View {
        HStack(spacing: 6) {
            Circle()
                .fill(dim ? Theme.meta : Theme.neon)
                .frame(width: 5, height: 5)
            Text(text)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(dim ? Theme.meta : Theme.neon)
                .lineLimit(1)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .background(Color.clear, in: RoundedRectangle(cornerRadius: 8))
        .overlay(
            RoundedRectangle(cornerRadius: 8)
                .stroke(dim ? Theme.hairline : Theme.neon.opacity(0.75), lineWidth: 1)
        )
        .shadow(color: dim ? .clear : Theme.neon.opacity(0.55), radius: dim ? 0 : 5)
    }
}

// MARK: - 灯牌胶囊（筛选 chip）

struct LampChip: View {
    let label: String
    let active: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(label)
                .font(.system(size: 13, weight: active ? .semibold : .regular))
                .foregroundStyle(active ? .white : Theme.meta)
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(
                    Capsule().fill(active ? Theme.neon.opacity(0.9) : Color.clear)
                )
                .overlay(
                    Capsule().stroke(active ? Theme.neon : Theme.hairline, lineWidth: 1)
                )
                .shadow(color: active ? Theme.neon.opacity(0.5) : .clear, radius: active ? 7 : 0)
        }
        .buttonStyle(.plain)
    }
}