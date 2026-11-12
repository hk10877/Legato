//
//  PartyReminder.swift
//  Legato
//
//  Created by Kumari, Harshita on 11/6/26.
//

import Foundation
import UserNotifications

// Sends a reminder before your scheduled party
enum PartyReminder {
    static let minutesBefore = 10

    // Schedules a notification 10 minutes before the party
    static func schedule(partyID: String, name: String, startAt: Date) {
        let fireDate = startAt.addingTimeInterval(TimeInterval(-minutesBefore * 60))
        guard fireDate > Date() else { return }

        let content = UNMutableNotificationContent()
        content.title = "🎧 \(name)"
        content.body = "Your listening party starts in \(minutesBefore) minutes."
        content.sound = .default

        let components = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute, .second], from: fireDate)
        let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: false)
        let request = UNNotificationRequest(identifier: "party-\(partyID)", content: content, trigger: trigger)

        Task {
            let center = UNUserNotificationCenter.current()
            let granted = (try? await center.requestAuthorization(options: [.alert, .sound])) ?? false
            guard granted else { return }
            try? await center.add(request)
        }
    }
}

