import AppKit
import Foundation
import SwiftUI

extension Color {
    init(_ hex: Int) {
        self.init(
            red: Double((hex >> 16) & 255) / 255, green: Double((hex >> 8) & 255) / 255,
            blue: Double(hex & 255) / 255)
    }
    static let ink = Color(0x111c34), soft = Color(0x607087), line = Color(0xdfe5ee), sea = Color(0x058050),
        ocean = Color(0x2165ed), iris = Color(0x7340db), amber = Color(0xaf5905), danger = Color(0xc42e3c)
}
func face(_ n: CGFloat, _ w: Font.Weight = .medium) -> Font { .system(size: n, weight: w) }
func digits(_ n: CGFloat, _ w: Font.Weight = .semibold) -> Font {
    .system(size: n, weight: w, design: .monospaced)
}
func timeOf(_ d: Date) -> String { timePrinter.string(from: d) }
private let timePrinter: DateFormatter = {
    let f = DateFormatter()
    f.dateFormat = "HH:mm:ss"
    return f
}()
let conceal = "•••.•••.•••.•••"
struct Badge: View {
    var title: String, color: Color
    var body: some View {
        HStack(spacing: 5) {
            Circle().fill(color).frame(width: 6, height: 6)
            Text(title).font(face(12, .semibold)).lineLimit(1).minimumScaleFactor(0.8)
        }.foregroundColor(color).padding(.horizontal, 8).padding(.vertical, 5).background(
            color.opacity(0.10), in: RoundedRectangle(cornerRadius: 7))
    }
}
struct CardWave: View {
    let tint: Color
    var body: some View {
        Canvas { ctx, size in
            let w = size.width
            let h = size.height
            for i in 0...5 {
                let f = Double(i)
                var p = Path()
                p.move(to: CGPoint(x: 0, y: h * 0.82))
                p.addCurve(
                    to: CGPoint(x: w * 0.52, y: h * (0.55 + f * 0.034)),
                    control1: CGPoint(x: w * 0.25, y: h * 0.85),
                    control2: CGPoint(x: w * 0.32, y: h * (0.46 + f * 0.045)))
                p.addCurve(
                    to: CGPoint(x: w * 1.02, y: h * (0.33 + f * 0.074)),
                    control1: CGPoint(x: w * 0.74, y: h * (0.66 + f * 0.023)),
                    control2: CGPoint(x: w * 0.81, y: h * (0.28 + f * 0.09)))
                ctx.stroke(p, with: .color(tint.opacity(0.23)), lineWidth: 0.7)
            }
        }.mask(LinearGradient(colors: [.clear, .white], startPoint: .leading, endPoint: .trailing))
    }
}
struct InfoCard: View {
    let title: String, symbol: String, color: Color, bg: Color, address: String, caption: String
    var status: String = "", tint = Color.sea
    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: symbol).font(face(24, .semibold)).foregroundColor(color)
                .frame(width: 48, height: 48).background(
                    color.opacity(0.11), in: RoundedRectangle(cornerRadius: 13))
            VStack(alignment: .leading, spacing: 5) {
                HStack(spacing: 6) {
                    Text(title).font(face(15, .bold))
                    if !status.isEmpty {
                        Text(status).font(face(11, .semibold)).padding(.horizontal, 6).padding(.vertical, 2)
                            .foregroundColor(tint).background(
                                tint.opacity(0.095), in: RoundedRectangle(cornerRadius: 5))
                    }
                }
                Text(address).font(digits(21, .bold)).minimumScaleFactor(0.54).lineLimit(1).textSelection(
                    .enabled)
                Text(caption).font(face(12)).foregroundColor(.soft).truncationMode(.tail).lineLimit(1)
            }.frame(maxWidth: .infinity, alignment: .leading)
        }
        .lineLimit(1).minimumScaleFactor(0.8).padding(.horizontal, 14).frame(
            maxWidth: .infinity, minHeight: 98, maxHeight: 98
        )
        .background(alignment: .trailing) { CardWave(tint: color).frame(width: 100) }
        .background(
            LinearGradient(colors: [bg, bg.opacity(0.8)], startPoint: .topLeading, endPoint: .bottomTrailing)
        )
        .clipShape(RoundedRectangle(cornerRadius: 15))
    }
}
struct SpeedChart: View {
    let data: [Sample]
    var body: some View {
        VStack(spacing: 2) {
            Canvas { ctx, size in
                let w = size.width - 8
                let h = size.height - 8
                for i in 0...3 {
                    let y = 4 + Double(i) * h / 3
                    var line = Path()
                    line.move(to: CGPoint(x: 4, y: y))
                    line.addLine(to: CGPoint(x: w + 4, y: y))
                    ctx.stroke(line, with: .color(.line), style: StrokeStyle(lineWidth: 0.8, dash: [4, 4]))
                }
                guard let last = data.last else { return }
                let peak = max(1024, data.map { max($0.down, $0.up) }.max() ?? 0) * 1.1
                for direction in 0...1 {
                    let c = direction == 0 ? Color.ocean : Color(0x08ae6d)
                    var line = Path()
                    let pts = data.map { v in
                        CGPoint(
                            x: 4 + w * max(0, 1 - last.time.timeIntervalSince(v.time) / 60),
                            y: h + 4 - h * (direction == 0 ? v.down : v.up) / peak)
                    }
                    line.addLines(pts)
                    if let a = pts.first, let p = pts.last {
                        var fill = line
                        fill.addLine(to: CGPoint(x: p.x, y: h + 4))
                        fill.addLine(to: CGPoint(x: a.x, y: h + 4))
                        fill.closeSubpath()
                        ctx.fill(
                            fill,
                            with: .linearGradient(
                                Gradient(colors: [c.opacity(0.23), c.opacity(0.03)]), startPoint: .zero,
                                endPoint: CGPoint(x: 0, y: h + 4)))
                        ctx.stroke(
                            line, with: .color(c),
                            style: StrokeStyle(lineWidth: 1.65, lineCap: .round, lineJoin: .round))
                        ctx.fill(
                            Path(ellipseIn: CGRect(x: p.x - 3.2, y: p.y - 3.2, width: 6.4, height: 6.4)),
                            with: .color(c))
                    }
                }
            }
            HStack {
                Text(lang("60 秒前", "60s ago"))
                Spacer()
                Text(lang("现在", "Now"))
            }.font(face(10)).foregroundColor(.soft)
        }
    }
}
struct TrafficStrip: View {
    let s: Snapshot
    func speed(_ down: Bool) -> some View {
        let latest = s.samples.last
        let str = latest.map { volume(down ? $0.down : $0.up, true) } ?? "—"
        return HStack(spacing: 6) {
            Image(systemName: down ? "arrow.down" : "arrow.up").font(face(18, .bold)).foregroundColor(
                down ? .ocean : .sea)
            Text(down ? lang("下载", "Download") : lang("上传", "Upload")).font(face(14, .semibold))
            Spacer()
            Text(str).font(face(17, .bold).monospacedDigit()).lineLimit(1).minimumScaleFactor(0.72)
        }
    }
    func slow(_ local: Bool) -> some View {
        let latency = (local ? s.cn : s.away).ms
        return HStack(spacing: 6) {
            Image(systemName: "stopwatch").foregroundColor(.soft)
            Text(local ? lang("国内", "China") : lang("海外", "Global")).font(face(13, .medium))
            Spacer()
            Text(latency.map { String($0) + " ms" } ?? "—").font(face(14, .semibold).monospacedDigit())
        }
    }
    var body: some View {
        HStack(spacing: 16) {
            VStack(spacing: 13) {
                speed(true)
                speed(false)
            }.frame(width: 205)
            Divider()
            SpeedChart(data: s.samples)
            Divider()
            VStack(spacing: 9) {
                slow(true)
                Divider()
                slow(false)
            }.frame(width: 132)
                .help(
                    lang(
                        "最近检测时，同组成功请求中较快的一次 HTTPS 响应耗时，包括建立连接。",
                        "Fastest successful HTTPS response in each group, including connection setup."))
        }.padding(.vertical, 12).padding(.horizontal, 17).frame(height: 98)
            .overlay(RoundedRectangle(cornerRadius: 13).stroke(Color.line, lineWidth: 1.2))
            .help(
                s.connected
                    ? lang("Clash 所有连接的实时合计速度", "Total throughput across all Clash connections")
                    : lang("当前网络接口的合计速度", "Total throughput on the current interface"))
    }
}
let appLocations = [
    "OpenAI": "ChatGPT", "Chrome": "Google Chrome", "Safari": "Safari", "微信": "WeChat", "ChatGPT": "ChatGPT",
    "谷歌 Gemini": "Gemini", "Gemini": "Gemini", "Codex": "Codex", "Firefox": "Firefox", "Claude": "Claude",
    "Edge": "Microsoft Edge", "小红书": "小红书", "抖音": "抖音",
]
private let iconCache = NSCache<NSString, NSImage>()
func localIcon(_ name: String, _ hint: String = "") -> NSImage? {
    let path = hint.isEmpty ? (appLocations[name].map { "/Applications/" + $0 + ".app" } ?? "") : hint
    guard !path.isEmpty else { return nil }
    if let a = iconCache.object(forKey: path as NSString) { return a }
    guard FileManager.default.fileExists(atPath: path) else { return nil }
    let a = NSWorkspace.shared.icon(forFile: path)
    iconCache.setObject(a, forKey: path as NSString)
    return a
}
struct Identity: View {
    var name: String, path = "", size: CGFloat
    var body: some View {
        Group {
            if let icon = localIcon(name, path) {
                Image(nsImage: icon).resizable().interpolation(.high).scaledToFit()
            } else if name == "小红书" {
                Text(lang("小红书", "RED")).font(.system(size: size * 0.26, weight: .heavy)).foregroundColor(
                    .white
                )
                .frame(width: size, height: size).background(
                    Color(0xfe2348), in: RoundedRectangle(cornerRadius: size * 0.23))
            } else if name == "抖音" {
                Image(systemName: "music.note").font(face(size * 0.57, .bold)).foregroundColor(.white)
                    .shadow(color: .pink, radius: 0, x: 1.6, y: 1).shadow(
                        color: .cyan, radius: 0, x: -1.6, y: -1
                    )
                    .frame(width: size, height: size).background(
                        .black, in: RoundedRectangle(cornerRadius: size * 0.23))
            } else {
                let shade = Color.ocean
                Image(
                    systemName: name == "谷歌 Gemini"
                        ? "sparkles" : (name == "微信" ? "bubble.left.and.bubble.right.fill" : "globe")
                )
                .font(face(size * 0.51)).foregroundColor(shade).frame(width: size, height: size).background(
                    shade.opacity(0.08), in: RoundedRectangle(cornerRadius: size * 0.22))
            }
        }.frame(width: size, height: size)
    }
}
