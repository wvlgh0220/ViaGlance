import Foundation

enum AppLanguage: String, CaseIterable {
    case system, en, zh
    static let key = "displayLanguage"
    static let changed = Notification.Name("ViaGlanceLanguageChanged")
    static func saved(in defaults: UserDefaults) -> Self {
        Self(rawValue: defaults.string(forKey: key) ?? "") ?? .system
    }
    func isEnglish(preferred: [String] = Locale.preferredLanguages) -> Bool {
        switch self {
        case .en: return true
        case .zh: return false
        case .system: return !(preferred.first?.lowercased().hasPrefix("zh") ?? false)
        }
    }
    // UI state only. Preferences used by network workers are read from UserDefaults.
    static var current = AppLanguage.saved(in: .standard)
}

func lang(_ zh: String, _ en: String) -> String {
    AppLanguage.current.isEnglish() ? en : zh
}

// Keep service IDs, original relay labels and route tags stable across language changes.
private let translations: [String: String] = [
    "小红书": "RedNote", "抖音": "Douyin", "谷歌 Gemini": "Google Gemini", "谷歌邮箱": "Gmail",
    "谷歌云端硬盘": "Google Drive", "谷歌文档": "Google Docs", "谷歌": "Google", "微信": "WeChat",
    "腾讯": "Tencent", "豆包": "Doubao", "深度求索": "DeepSeek", "剪映": "Jianying", "淘宝": "Taobao",
    "京东": "JD.com", "百度": "Baidu", "哔哩哔哩": "Bilibili", "微博": "Weibo", "知乎": "Zhihu",
    "微软": "Microsoft", "苹果": "Apple", "飞书": "Feishu", "腾讯会议": "Tencent Meeting", "钉钉": "DingTalk",
    "支付宝": "Alipay", "未知应用": "Unknown app", "IP 连接": "IP connection", "固定线路": "Fixed exit",
    "直连": "Direct", "代理": "Proxy", "未识别": "Unknown", "已拦截": "Blocked", "局域网": "LAN",
    "网络未连接": "Offline", "全局直连": "Direct only", "自动选优": "Auto select", "故障切换": "Fallback",
    "负载均衡": "Load balance", "全局模式": "Global mode", "手动选择": "Manual", "自选中转": "Custom relay",
    "未捕捉到": "Not seen", "未走直连": "Not direct", "线路异常": "Wrong route", "出口待确认": "Unverified",
    "地址匹配": "IP match", "地址不同": "Mismatch", "已直连": "Direct", "线路已核对": "Route OK",
    "出口异常，跳过": "Skipped", "出口未核实": "Unverified",
    "网络已变化，请重新自检": "Network changed. Check again.",
    "网络或对照地址有变化，请重新自检": "Network or expected IP changed. Check again.",
    "核对公网出口和所选网站…": "Checking public IPs and selected sites…",
    "先在设置中关注常用服务": "Pin a service in Settings first.",
]
func englishName(_ key: String) -> String { translations[key] ?? key }
func tr(_ key: String) -> String { lang(key, englishName(key)) }
func relayTitle(_ value: String) -> String {
    var label = cleanRelay(value)
    guard AppLanguage.current.isEnglish() else { return label }
    for (key, english) in [
        ("香港", "Hong Kong"), ("东京", "Tokyo"), ("法兰克福", "Frankfurt"), ("加州", "California"),
        ("新加坡", "Singapore"), ("洛杉矶", "Los Angeles"),
    ] {
        label = label.replacingOccurrences(of: key, with: english)
    }
    return englishName(label)
}
private let commonPlaces = [
    "长沙": "Changsha", "重庆": "Chongqing", "长春": "Changchun", "西安": "Xi’an", "厦门": "Xiamen", "陕西": "Shaanxi",
    "中国": "China", "美国": "United States", "香港": "Hong Kong", "澳门": "Macao", "台湾": "Taiwan",
    "英国": "United Kingdom", "日本": "Japan", "新加坡": "Singapore", "德国": "Germany", "加利福尼亚州": "California",
    "旧金山": "San Francisco", "洛杉矶": "Los Angeles", "纽约": "New York", "东京": "Tokyo", "内华达州": "Nevada",
    "华盛顿州": "Washington", "西雅图": "Seattle", "圣何塞": "San Jose",
]
func placeTitle(_ value: String) -> String {
    guard AppLanguage.current.isEnglish() else { return value }
    return value.components(separatedBy: " · ").map { part in
        if let known = commonPlaces[part] { return known }
        guard part.range(of: "\\p{Han}", options: .regularExpression) != nil else { return part }
        let latin = part.applyingTransform(.mandarinToLatin, reverse: false)?.applyingTransform(
            .stripDiacritics, reverse: false)
        return latin?.replacingOccurrences(of: " ", with: "").capitalized ?? part
    }.joined(separator: " · ")
}
