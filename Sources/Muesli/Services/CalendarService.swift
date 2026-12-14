import EventKit
import Foundation

protocol CalendarSource {
  func upcoming() async throws -> [Appointment]
}

final class AppleCalendar: CalendarSource {
  private let store = EKEventStore()

  func upcoming() async throws -> [Appointment] {
    guard try await store.requestFullAccessToEvents() else {
      throw Problem("Allow Calendar access in System Settings.")
    }
    let predicate = store.predicateForEvents(
      withStart: Date(), end: Date().addingTimeInterval(86400 * 3), calendars: nil)
    return store.events(matching: predicate)
      .filter { !$0.isAllDay }
      .sorted { $0.startDate < $1.startDate }
      .prefix(20)
      .map {
        Appointment(
          id: "\($0.calendarItemIdentifier)-\($0.startDate.timeIntervalSince1970)",
          title: $0.title ?? "Meeting",
          start: $0.startDate
        )
      }
  }
}
