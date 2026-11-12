//
//  AlbumSearchService.swift
//  Legato
//
//  Created by Kumari, Harshita on 11/6/26.
//

import Foundation

// One album from the search
struct AlbumResult {
    let collectionID: Int
    let title: String
    let artist: String
    let artworkURL: URL?
    let releaseDate: Date

    // True if the album came out recently enough for a party
    var isRecentRelease: Bool {
        let cutoff = Calendar.current.date(byAdding: .day, value: -PartyConfig.releaseWindowDays, to: Date()) ?? Date()
        return releaseDate >= cutoff
    }
}

// Searches Apple Music for albums and their songs
enum AlbumSearchService {
    // What Apple sends back for an album search
    private struct SearchResponse: Decodable {
        let results: [AlbumJSON]
    }

    // One album in Apple's reply
    private struct AlbumJSON: Decodable {
        let collectionId: Int
        let collectionName: String
        let artistName: String
        let artworkUrl100: String?
        let releaseDate: String?
    }

    // What Apple sends back for an album's songs
    private struct LookupResponse: Decodable {
        let results: [TrackJSON]
    }

    // One song in Apple's reply
    private struct TrackJSON: Decodable {
        let wrapperType: String
        let trackName: String?
        let previewUrl: String?
        let trackNumber: Int?
        let discNumber: Int?
    }

    // Finds albums for a search word, newest first
    static func searchAlbums(term: String) async throws -> [AlbumResult] {
        var components = URLComponents(string: "https://itunes.apple.com/search")!
        components.queryItems = [
            URLQueryItem(name: "term", value: term),
            URLQueryItem(name: "entity", value: "album"),
            URLQueryItem(name: "limit", value: "50"),
            URLQueryItem(name: "country", value: "US")
        ]
        let (data, _) = try await URLSession.shared.data(from: components.url!)
        let response = try JSONDecoder().decode(SearchResponse.self, from: data)

        let formatter = ISO8601DateFormatter()
        let albums: [AlbumResult] = response.results.compactMap { album in
            guard let dateString = album.releaseDate,
                  let date = formatter.date(from: dateString) else { return nil }
            let artwork = album.artworkUrl100?.replacingOccurrences(of: "100x100bb", with: "600x600bb")
            return AlbumResult(collectionID: album.collectionId,
                               title: album.collectionName,
                               artist: album.artistName,
                               artworkURL: artwork.flatMap { URL(string: $0) },
                               releaseDate: date)
        }
        return albums.sorted { $0.releaseDate > $1.releaseDate }
    }

    // Gets the songs of one album in order
    static func fetchTracks(collectionID: Int) async throws -> [PartyTrack] {
        var components = URLComponents(string: "https://itunes.apple.com/lookup")!
        components.queryItems = [
            URLQueryItem(name: "id", value: String(collectionID)),
            URLQueryItem(name: "entity", value: "song"),
            URLQueryItem(name: "limit", value: "200"),
            URLQueryItem(name: "country", value: "US")
        ]
        let (data, _) = try await URLSession.shared.data(from: components.url!)
        let response = try JSONDecoder().decode(LookupResponse.self, from: data)

        return response.results
            .filter { $0.wrapperType == "track" }
            .sorted { ($0.discNumber ?? 1, $0.trackNumber ?? 0) < ($1.discNumber ?? 1, $1.trackNumber ?? 0) }
            .compactMap { track in
                guard let name = track.trackName,
                      let preview = track.previewUrl,
                      let url = URL(string: preview) else { return nil }
                return PartyTrack(title: name, previewURL: url, durationMs: PartyConfig.trackDurationMs)
            }
    }
}

