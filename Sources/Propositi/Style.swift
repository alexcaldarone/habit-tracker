import SwiftUI
import PropositiCore

enum Ink {
    static func rgb(_ value: Int) -> Color {
        Color(.sRGB, red:Double(value >> 16 & 255)/255, green:Double(value >> 8 & 255)/255, blue:Double(value & 255)/255)
    }
    static let canvas = rgb(0xffffff), subtle = rgb(0xf6f8fa), inset = rgb(0xeff2f5)
    static let border = rgb(0xd0d7de), line = rgb(0xd8dee4), text = rgb(0x1f2328), muted = rgb(0x59636e)
    static let blue = rgb(0x0969da), green = rgb(0x1a7f37), red = rgb(0xcf222e)
    static let levels = [0xebedf0,0x9be9a8,0x40c463,0x30a14e,0x216e39].map(rgb)
}
struct Brand: View {
    var body: some View {
        HStack(spacing:7) {
            VStack(spacing:2) {
                HStack(spacing:2) { cell(2); cell(1) }
                HStack(spacing:2) { cell(3); cell(4) }
            }.accessibilityHidden(true)
            Text("Propositi").fontWeight(.semibold)
        }
    }
    func cell(_ level: Int) -> some View { RoundedRectangle(cornerRadius:2).fill(Ink.levels[level]).frame(width:8,height:8) }
}
struct ActionStyle: ButtonStyle {
    var primary = false
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.font(.system(size:13,weight:.medium)).padding(.horizontal,10).padding(.vertical,6)
            .foregroundStyle(primary ? .white : Ink.text)
            .background(primary ? Ink.green : Ink.subtle, in: RoundedRectangle(cornerRadius:6))
            .overlay(RoundedRectangle(cornerRadius:6).strokeBorder(primary ? Ink.green : Ink.border))
            .opacity(configuration.isPressed ? 0.7 : 1)
    }
}
extension View {
    func trackedLabel() -> some View { self.font(.system(size:10,weight:.semibold,design:.monospaced)).tracking(1).foregroundStyle(Ink.muted) }
    func panelFrame() -> some View { self.clipShape(RoundedRectangle(cornerRadius:7)).overlay(RoundedRectangle(cornerRadius:7).strokeBorder(Ink.border)) }
}
func displayDate(_ day: Day) -> String { day.date().formatted(date:.abbreviated,time:.omitted) }
func rangeTitle(_ monday: Day) -> String {
    let last = monday.adding(6)
    if monday.parts.month == last.parts.month {
        return "\(monday.parts.day!)–\(last.parts.day!) " + last.date().formatted(.dateTime.month(.wide))
    }
    return monday.date().formatted(.dateTime.month(.abbreviated).day()) + " – " + last.date().formatted(.dateTime.month(.abbreviated).day())
}
