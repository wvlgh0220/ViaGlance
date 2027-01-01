import SwiftUI

struct LayoutSize {
    let width: CGFloat, height: CGFloat
    init(_ s: CGSize) {
        width = s.width
        height = s.height
    }
    var narrow: Bool { width < 550 }
    var small: Bool { width < 650 }
    var medium: Bool { width < 910 }
    var short: Bool { height < 560 }
    var inline: Bool { height < (narrow ? 640 : 520) }
    var margin: CGFloat { narrow ? 10 : medium ? 13 : 19 }
    var gap: CGFloat { medium ? 8 : 12 }
    var inset: CGFloat { medium ? 9 : 15 }
    var source: CGFloat { medium ? min(144, width * 0.166) : 155 }
    var route: CGFloat { medium ? min(114, width * 0.143) : 133 }
    var exit: CGFloat { medium ? min(168, width * 0.21) : 182 }
    var available: CGFloat { max(0, width - 2 * margin) }
    var smallHeader: Bool { width < 700 }
    var titleHeight: CGFloat { short || narrow ? 44 : medium ? 49 : 56 }
    var tiny: Bool { width < 430 }
}
struct CardSet: View {
    let size: LayoutSize
    let cards: [InfoCard]
    var body: some View {
        if size.narrow {
            VStack(spacing: 5) {
                ForEach(0..<cards.count, id: \.self) { i in
                    let c = cards[i]
                    HStack(spacing: 8) {
                        Image(systemName: c.symbol).font(face(15, .semibold)).foregroundColor(c.color).frame(
                            width: 23)
                        VStack(alignment: .leading, spacing: 1) {
                            HStack(spacing: 5) {
                                Text(c.title).font(face(13, .semibold)).lineLimit(1).minimumScaleFactor(0.7)
                                if !c.status.isEmpty {
                                    Text(c.status).foregroundColor(c.tint).font(face(10, .bold))
                                }
                            }
                            Text(c.caption).font(face(11)).foregroundColor(.soft).lineLimit(1)
                                .minimumScaleFactor(0.83).truncationMode(.middle).help(c.caption)
                        }.frame(maxWidth: .infinity, alignment: .leading)
                        Text(c.address).font(digits(size.tiny ? 14 : 16)).lineLimit(1)
                            .minimumScaleFactor(0.65).frame(
                                width: size.tiny ? 145 : 175, alignment: .trailing
                            ).textSelection(.enabled)
                    }.padding(.horizontal, 10).frame(height: 44)
                        .background(c.bg, in: RoundedRectangle(cornerRadius: 10))
                }
            }
        } else if size.medium {
            HStack(spacing: 8) {
                ForEach(0..<cards.count, id: \.self) { i in
                    let c = cards[i]
                    VStack(alignment: .leading, spacing: 5) {
                        HStack(spacing: 5) {
                            Image(systemName: c.symbol).foregroundColor(c.color)
                            Text(c.title).font(face(13, .semibold)).lineLimit(1).minimumScaleFactor(0.7)
                            if !c.status.isEmpty {
                                Spacer(minLength: 0)
                                Text(c.status).font(face(10, .semibold)).foregroundColor(c.tint)
                                    .padding(.horizontal, 4).padding(.vertical, 2).background(
                                        c.tint.opacity(0.09), in: RoundedRectangle(cornerRadius: 5))
                            }
                        }.lineLimit(1).minimumScaleFactor(0.85).frame(height: 18)
                        Text(c.address).font(digits(min(20, size.width / 36), .bold)).lineLimit(1)
                            .minimumScaleFactor(0.64).textSelection(.enabled)
                        Text(c.caption).font(face(11)).foregroundColor(.soft).lineLimit(1).minimumScaleFactor(
                            0.83
                        ).truncationMode(.middle).help(c.caption)
                    }.padding(.horizontal, 10).frame(
                        width: (size.available - 16) / 3, height: 84, alignment: .leading
                    )
                    .background(alignment: .trailing) { CardWave(tint: c.color).frame(width: 55) }
                    .background(c.bg, in: RoundedRectangle(cornerRadius: 12)).clipped()
                }
            }
        } else {
            HStack(spacing: 12) {
                ForEach(0..<cards.count, id: \.self) { i in
                    cards[i].frame(width: (size.available - 24) / 3)
                }
            }
        }
    }
}
struct AdaptiveTraffic: View {
    let size: LayoutSize
    let s: Snapshot
    var strip: TrafficStrip { TrafficStrip(s: s) }
    func value(_ down: Bool) -> some View {
        let last = s.samples.last
        return HStack(spacing: 4) {
            Image(systemName: down ? "arrow.down" : "arrow.up").foregroundColor(down ? .ocean : .sea)
            Text(down ? lang("下载", "Download") : lang("上传", "Upload"))
            Text(last.map { volume(down ? $0.down : $0.up, true) } ?? "—").font(
                face(13, .bold).monospacedDigit())
        }.lineLimit(1).minimumScaleFactor(0.72).font(face(12, .semibold))
    }
    func latency(_ local: Bool) -> some View {
        HStack(spacing: 5) {
            Image(systemName: "stopwatch")
            Text(local ? lang("国内", "China") : lang("海外", "Global"))
            Text((local ? s.cn : s.away).ms.map { String($0) + " ms" } ?? "—").monospacedDigit()
        }.foregroundColor(.soft).font(face(12, .medium)).lineLimit(1)
    }
    var body: some View {
        if size.narrow {
            VStack(spacing: 4) {
                HStack {
                    value(true)
                    Spacer(minLength: 4)
                    value(false)
                }
                SpeedChart(data: s.samples).frame(height: 45)
                HStack {
                    latency(true)
                    Spacer(minLength: 4)
                    latency(false)
                }
            }.padding(.horizontal, 12).padding(.vertical, 7)
                .overlay(RoundedRectangle(cornerRadius: 10).stroke(Color.line))
        } else if size.medium {
            HStack(spacing: 9) {
                VStack(alignment: .leading, spacing: 12) {
                    value(true)
                    value(false)
                }.frame(width: 154, alignment: .leading)
                Divider()
                SpeedChart(data: s.samples)
                Divider()
                VStack(alignment: .leading, spacing: 12) {
                    latency(true)
                    latency(false)
                }.frame(width: 121, alignment: .leading)
            }.padding(10).frame(height: 80).overlay(RoundedRectangle(cornerRadius: 11).stroke(Color.line))
        } else {
            strip
        }
    }
}
