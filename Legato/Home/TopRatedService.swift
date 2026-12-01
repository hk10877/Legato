//
//  TopRatedService.swift
//  Legato
//

import Foundation
import FirebaseFirestore

// Works out the best rated albums for Home
class TopRatedService {

    // finds the best rated albums, highest first
    static func fetchTopAlbums(limit: Int, completion: @escaping ([RatedAlbum]) -> Void) {
        if limit < 1 {
            completion([])
            return
        }

        RatingService.db.collection(RatingService.songsCollection).whereField("ratingCount", isGreaterThan: 0).getDocuments { snapshot, error in
            guard let snapshot = snapshot, error == nil else {
                completion([])
                return
            }

            // collect the song averages for each album
            var songAveragesByAlbum: [Int: [Double]] = [:]
            for document in snapshot.documents {
                let data = document.data()
                let albumID = data["albumID"] as? Int ?? 0
                let total = data["ratingTotal"] as? Int ?? 0
                let count = data["ratingCount"] as? Int ?? 0
                if albumID > 0 && count > 0 {
                    let songAverage = Double(total) / Double(count)
                    if var list = songAveragesByAlbum[albumID] {
                        list.append(songAverage)
                        songAveragesByAlbum[albumID] = list
                    } else {
                        songAveragesByAlbum[albumID] = [songAverage]
                    }
                }
            }

            // average each album and sort high to low
            var averages: [(albumID: Int, average: Double)] = []
            for (albumID, songAverages) in songAveragesByAlbum {
                let average = songAverages.reduce(0, +) / Double(songAverages.count)
                averages.append((albumID: albumID, average: average))
            }
            averages.sort { $0.average > $1.average }
            let best = Array(averages.prefix(limit))

            if best.isEmpty {
                completion([])
                return
            }

            // look up each album, then put the results back in order
            var results: [RatedAlbum?] = Array(repeating: nil, count: best.count)
            var finished = 0
            for (index, entry) in best.enumerated() {
                MusicSearchService.fetchAlbum(albumID: entry.albumID) { album, _ in
                    if let album = album {
                        results[index] = RatedAlbum(album: album, average: entry.average)
                    }
                    finished += 1
                    if finished == best.count {
                        completion(results.compactMap { $0 })
                    }
                }
            }
        }
    }
}
