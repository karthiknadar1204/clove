import Foundation
import Testing
import MorrowCore

struct ClockTimeTests {
    @Test func everyMinuteCanBeEnteredWithOrWithoutTheSeparator() throws {
        for hour in 0..<24 {
            for minute in 0..<60 {
                let text = String(format: "%02d:%02d", hour, minute)
                let time = try #require(ClockTime(text))
                #expect(time.hour == hour && time.minute == minute)
                #expect(ClockTime.editingText(text.replacingOccurrences(of: ":", with: "")) == text)
            }
        }
    }

    @Test(arguments: ["12345", "12:345", "24:00", "2360", "23:60", ":30", "2:0:1", "23::00",
                      "00:0a", "12:bad:34", "-1:00", "1 234", "12:34 ", "🕓", "12:٣٤"])
    func rejectsInvalidEdits(_ text: String) {
        #expect(ClockTime.editingText(text) == nil)
        #expect(ClockTime(text) == nil)
    }

    @Test func incompleteEditsCannotBeReviewed() {
        for input in ["", "2", "23", "23:", "23:5", "123", "9:"] {
            #expect(ClockTime.editingText(input) != nil)
            #expect(ClockTime(input) == nil)
        }
        #expect(ClockTime.editingText("9:35") == "09:35")
        #expect(ClockTime.editingText("235") == "23:5")
    }
}
