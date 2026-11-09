//
//  MusicSearchService.swift
//  Legato
//

import UIKit

// The only place in the app that talks to Apple's free iTunes music catalog
class MusicSearchService {

    // Searches for albums; gives back nil if the request failed
    static func searchAlbums(term: String, completion: @escaping ([Album]?) -> Void) {
        guard let url = searchURL(term: term, entity: "album") else {
            completion(nil)
            return
        }
        fetchItems(url: url) { items in
            guard let items = items else {
                completion(nil)
                return
            }
            completion(items.compactMap { makeAlbum(from: $0) })
        }
    }

    // Searches for songs; gives back nil if the request failed
    static func searchSongs(term: String, completion: @escaping ([Song]?) -> Void) {
        guard let url = searchURL(term: term, entity: "song") else {
            completion(nil)
            return
        }
        fetchItems(url: url) { items in
            guard let items = items else {
                completion(nil)
                return
            }
            completion(items.compactMap { makeSong(from: $0) })
        }
    }

    // Loads one album and its songs in track order; the album is nil if it couldn't be loaded
    static func fetchAlbum(albumID: Int, completion: @escaping (Album?, [Song]) -> Void) {
        var components = URLComponents(string: "https://itunes.apple.com/lookup")
        components?.queryItems = [
            URLQueryItem(name: "id", value: String(albumID)),
            URLQueryItem(name: "entity", value: "song"),
            URLQueryItem(name: "country", value: "US")
        ]
        guard let url = components?.url else {
            completion(nil, [])
            return
        }
        fetchItems(url: url) { items in
            guard let items = items else {
                completion(nil, [])
                return
            }
            var album: Album?
            var songs: [Song] = []
            for item in items {
                if item.wrapperType == "collection" {
                    album = makeAlbum(from: item)
                } else if item.wrapperType == "track", let song = makeSong(from: item) {
                    songs.append(song)
                }
            }
            // Sorts by disc first, then by track number
            songs.sort { first, second in
                if first.discNumber != second.discNumber {
                    return first.discNumber < second.discNumber
                }
                return first.trackNumber < second.trackNumber
            }
            completion(album, songs)
        }
    }

    // Downloads a cover image; gives back nil if there's no URL or the download fails
    static func loadImage(url: URL?, completion: @escaping (UIImage?) -> Void) {
        guard let url = url else {
            completion(nil)
            return
        }
        URLSession.shared.dataTask(with: url) { data, _, _ in
            DispatchQueue.main.async {
                if let data = data {
                    completion(UIImage(data: data))
                } else {
                    completion(nil)
                }
            }
        }.resume()
    }

    // Builds the search URL; URLComponents safely handles spaces and symbols in the term
    private static func searchURL(term: String, entity: String) -> URL? {
        var components = URLComponents(string: "https://itunes.apple.com/search")
        components?.queryItems = [
            URLQueryItem(name: "term", value: term),
            URLQueryItem(name: "entity", value: entity),
            URLQueryItem(name: "limit", value: "25"),
            URLQueryItem(name: "country", value: "US")
        ]
        return components?.url
    }

    // Downloads and decodes Apple's results, then calls back on the main thread
    private static func fetchItems(url: URL, completion: @escaping ([ITunesItem]?) -> Void) {
        URLSession.shared.dataTask(with: url) { data, _, error in
            DispatchQueue.main.async {
                guard let data = data, error == nil else {
                    completion(nil)
                    return
                }
                let response = try? JSONDecoder().decode(ITunesResponse.self, from: data)
                completion(response?.results)
            }
        }.resume()
    }

    // Turns an Apple result into an Album, or nil if key info is missing
    private static func makeAlbum(from item: ITunesItem) -> Album? {
        guard let id = item.collectionId, let title = item.collectionName else {
            return nil
        }
        return Album(id: id,
                     title: title,
                     artist: item.artistName ?? "",
                     artworkURL: bigArtworkURL(item.artworkUrl100),
                     year: String((item.releaseDate ?? "").prefix(4)))
    }

    // Turns an Apple result into a Song, or nil if key info is missing
    private static func makeSong(from item: ITunesItem) -> Song? {
        guard let id = item.trackId, let title = item.trackName, let albumID = item.collectionId else {
            return nil
        }
        var previewURL: URL?
        if let preview = item.previewUrl {
            previewURL = URL(string: preview)
        }
        return Song(id: id,
                    title: title,
                    artist: item.artistName ?? "",
                    albumID: albumID,
                    albumTitle: item.collectionName ?? "",
                    artworkURL: bigArtworkURL(item.artworkUrl100),
                    previewURL: previewURL,
                    trackNumber: item.trackNumber ?? 0,
                    discNumber: item.discNumber ?? 1,
                    durationMs: item.trackTimeMillis ?? 0)
    }

    // Swaps Apple's small 100px cover for a sharp 600px one
    private static func bigArtworkURL(_ small: String?) -> URL? {
        guard let small = small else {
            return nil
        }
        return URL(string: small.replacingOccurrences(of: "100x100bb", with: "600x600bb"))
    }
}
