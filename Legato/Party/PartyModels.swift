//
//  PartyModels.swift
//  Legato
//
//  Created by Kumari, Harshita on 11/6/26.
//

import Foundation
import FirebaseFirestore

// Settings used across Listening Party
enum PartyConfig {
    static let releaseWindowDays = 3650
    static let trackDurationMs = 30_000
    static let maxDriftSeconds = 1.5
    static let pausedListingHours: Double = 12
    static let vibes = ["Chill", "Study", "Hype", "Discover", "Late Night"]
}

// Who can see a party
enum PartyVisibility: String {
    case everyone
    case followers
}

// Errors we show when hosting fails
enum PartyError: LocalizedError {
    case notSignedIn

    var errorDescription: String? {
        switch self {
        case .notSignedIn: return "You need to be logged in to host a party."
        }
    }
}

// One song in a party
struct PartyTrack {
    let title: String
    let previewURL: URL
    let durationMs: Int

    // Turns the song into data we can save
    var dictionary: [String: Any] {
        ["title": title, "previewURL": previewURL.absoluteString, "durationMs": durationMs]
    }
}

extension PartyTrack {
    // Reads a song from saved data
    init?(dictionary: [String: Any]) {
        guard let title = dictionary["title"] as? String,
              let urlString = dictionary["previewURL"] as? String,
              let url = URL(string: urlString) else { return nil }
        self.title = title
        self.previewURL = url
        self.durationMs = dictionary["durationMs"] as? Int ?? PartyConfig.trackDurationMs
    }
}

// Is the music playing, which song, and how far in
struct PlaybackState {
    var isPlaying: Bool
    var trackIndex: Int
    var positionMs: Int
    var updatedAt: Date

    // Turns this into data we can save
    var dictionary: [String: Any] {
        ["isPlaying": isPlaying, "trackIndex": trackIndex, "positionMs": positionMs, "updatedAt": Timestamp(date: updatedAt)]
    }
}

extension PlaybackState {
    // Reads the playback info from saved data
    init(dictionary: [String: Any]) {
        isPlaying = dictionary["isPlaying"] as? Bool ?? false
        trackIndex = dictionary["trackIndex"] as? Int ?? 0
        positionMs = dictionary["positionMs"] as? Int ?? 0
        updatedAt = (dictionary["updatedAt"] as? Timestamp)?.dateValue() ?? Date()
    }
}

// Whether a party is upcoming, live or ended
enum PartyPhase {
    case upcoming(startsIn: TimeInterval)
    case live(trackIndex: Int, positionMs: Int, isPlaying: Bool)
    case ended
}

// One listening party
struct ListeningParty {
    let id: String
    let name: String
    let description: String
    let vibes: [String]
    let hostUid: String
    let hostName: String
    let albumTitle: String
    let albumArtist: String
    let artworkURL: URL?
    let releaseDate: Date
    let tracks: [PartyTrack]
    let startAt: Date
    let endsAt: Date
    let visibility: PartyVisibility
    let playback: PlaybackState

    // Length of all the songs together
    var totalDurationMs: Int { tracks.reduce(0) { $0 + $1.durationMs } }

    // Time left from this song to the end of the party
    func remainingMs(from index: Int, positionMs: Int) -> Int {
        guard index < tracks.count else { return 0 }
        return tracks[index...].reduce(0) { $0 + $1.durationMs } - positionMs
    }

    // Works out if the party is upcoming, live or ended right now
    func phase(at now: Date = Date()) -> PartyPhase {
        if tracks.isEmpty || playback.trackIndex >= tracks.count { return .ended }
        if now < startAt { return .upcoming(startsIn: startAt.timeIntervalSince(now)) }

        var index = playback.trackIndex
        var position = playback.positionMs
        if playback.isPlaying {
            position += Int(now.timeIntervalSince(playback.updatedAt) * 1000)
        }
        position = max(0, position)

        while index < tracks.count && position >= tracks[index].durationMs {
            position -= tracks[index].durationMs
            index += 1
        }
        if index >= tracks.count { return .ended }
        return .live(trackIndex: index, positionMs: position, isPlaying: playback.isPlaying)
    }

    // Quick checks for the party's phase
    var isUpcoming: Bool { if case .upcoming = phase() { return true } else { return false } }
    var isLive: Bool { if case .live = phase() { return true } else { return false } }
    var isEnded: Bool { if case .ended = phase() { return true } else { return false } }
}

extension ListeningParty {
    // Reads a party from saved data
    init?(document: DocumentSnapshot) {
        guard let data = document.data(with: .estimate),
              let name = data["name"] as? String,
              let hostUid = data["hostUid"] as? String,
              let startAt = (data["startAt"] as? Timestamp)?.dateValue() else { return nil }

        self.id = document.documentID
        self.name = name
        self.description = data["description"] as? String ?? ""
        self.vibes = data["vibes"] as? [String] ?? []
        self.hostUid = hostUid
        self.hostName = data["hostName"] as? String ?? "listener"
        self.albumTitle = data["albumTitle"] as? String ?? ""
        self.albumArtist = data["albumArtist"] as? String ?? ""
        self.artworkURL = URL(string: data["artworkURL"] as? String ?? "")
        self.releaseDate = (data["releaseDate"] as? Timestamp)?.dateValue() ?? startAt
        let trackDicts = data["tracks"] as? [[String: Any]] ?? []
        self.tracks = trackDicts.compactMap { PartyTrack(dictionary: $0) }
        self.startAt = startAt
        self.endsAt = (data["endsAt"] as? Timestamp)?.dateValue() ?? startAt
        self.visibility = PartyVisibility(rawValue: data["visibility"] as? String ?? "") ?? .everyone
        self.playback = PlaybackState(dictionary: data["playback"] as? [String: Any] ?? [:])
    }
}

// One chat message in a party
struct PartyMessage {
    let id: String
    let uid: String
    let name: String
    let text: String
    let createdAt: Date
}

extension PartyMessage {
    // Reads a chat message from saved data
    init?(document: DocumentSnapshot) {
        guard let data = document.data(with: .estimate),
              let uid = data["uid"] as? String,
              let text = data["text"] as? String else { return nil }
        self.id = document.documentID
        self.uid = uid
        self.name = data["name"] as? String ?? "listener"
        self.text = text
        self.createdAt = (data["createdAt"] as? Timestamp)?.dateValue() ?? Date()
    }
}

