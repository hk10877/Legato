//
//  PartyCalendar.swift
//  Legato
//
//  Created by Kumari, Harshita on 11/6/26.
//

import EventKit

// Adds listening parties to the phone's calendar
enum PartyCalendar {
    private static let store = EKEventStore()

    // Asks to add events to the calendar
    static func requestAccess() async -> Bool {
        do {
            return try await store.requestWriteOnlyAccessToEvents()
        } catch {
            return false
        }
    }

    // Makes a calendar event for a party with a 10 minute alert
    static func makeEvent(for party: ListeningParty) -> EKEvent {
        let event = EKEvent(eventStore: store)
        event.title = "🎧 \(party.name)"
        event.startDate = party.startAt
        let length = max(Double(party.totalDurationMs) / 1000, 30 * 60)
        event.endDate = party.startAt.addingTimeInterval(length)
        event.notes = "Listening party for \(party.albumTitle) by \(party.albumArtist).\nHosted by @\(party.hostName) on Legato."
        event.calendar = store.defaultCalendarForNewEvents
        event.addAlarm(EKAlarm(relativeOffset: -10 * 60))
        return event
    }

    // Saves the event to the calendar
    static func save(_ event: EKEvent) throws {
        try store.save(event, span: .thisEvent)
    }
}

