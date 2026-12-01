//
//  RecentlyListenedService.swift
//  Legato
//

import Foundation
import FirebaseFirestore

// Finds the albums the user listened to recently
class RecentlyListenedService {

    // the albums of your most recently opened songs, newest first, each album only once
    static func fetchRecentAlbums(limit: Int, completion: @escaping ([Album]) -> Void) {
        let uid = UserProfileService.myUid
        guard !uid.isEmpty, limit > 0 else {
            completion([])
            return
        }

        // reads extra songs, because several songs can come from the same album
        RatingService.db.collection("users").document(uid).collection("listens")
            .order(by: "viewedAt", descending: true)
            .limit(to: 30)
            .getDocuments { snapshot, error in
                guard let snapshot = snapshot, error == nil else {
                    completion([])
                    return
                }

                // album IDs in order of most recent listen, with repeats removed
                var albumIDs: [Int] = []
                for document in snapshot.documents {
                    if let albumID = document.data()["albumID"] as? Int, !albumIDs.contains(albumID) {
                        albumIDs.append(albumID)
                    }
                }
                let chosen = Array(albumIDs.prefix(limit))
                if chosen.isEmpty {
                    completion([])
                    return
                }

                // look up each album, then put the results back in order
                var results: [Album?] = Array(repeating: nil, count: chosen.count)
                var finished = 0
                for (index, albumID) in chosen.enumerated() {
                    MusicSearchService.fetchAlbum(albumID: albumID) { album, _ in
                        results[index] = album
                        finished += 1
                        if finished == chosen.count {
                            completion(results.compactMap { $0 })
                        }
                    }
                }
            }
    }
}
