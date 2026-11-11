//
//  RatingService.swift
//  Legato
//
//  Created by Alisha Madhuvarshi on 11/7/26.
//

import UIKit
import FirebaseAuth
import FirebaseFirestore

class RatingService {
    
    // names of collections connected to Firestore
    static let ratingsCollection = "ratings"
    static let songsCollection = "songs"
    
    // rating stored in Firestore for song currently on screen
    var savedRating = 0
    
    // single database
    static let db = Firestore.firestore()
    
    // returns current user's id
    static func currentUserId() -> String? {
        return Auth.auth().currentUser?.uid
    }
    
    // returns userId with songId to match Firestore format
    static func ratingDocumentName(userId: String, songId: Int) -> String {
        return userId + "_" + String(songId)
    }
    
    // convert rating from 1 to 10 to stars scale from 1 to 5
    static func convertStarText(fromHalfStars halfStars: Double) -> String {
        return String(format: "%.1f", halfStars / 2)
    }
    
    static func fetchMyRating(songId: Int, completion: @escaping (Int?, Bool) -> Void) {
        guard let userId = currentUserId() else {
            completion(nil, true)
            return
        }
        
        let documentName = ratingDocumentName(userId: userId, songId: songId)
        db.collection(ratingsCollection).document(documentName).getDocument { snapshot, error in
            guard let snapshot = snapshot, error == nil else {
                // error in Firestore
                completion(nil, true)
                return
            }
            
            // user has not rated song
            if !snapshot.exists {
                completion(nil, false)
                return
            }
            
            // rating exists and must be whole number from 1 to 10
            guard let value = snapshot.data()?["value"] as? Int else {
                completion(nil, true)
                return
            }
            
            completion(value, false)
        }
    }
    
    static func saveRating(song: Song, value: Int?, completion: @escaping (Bool) -> Void) {
        // if user is not signed in
        guard let userId = currentUserId() else {
            completion(false)
            return
        }
        // if rating is not between 1 to 10
        if let value = value, value < 1 || value > 10 {
            completion(false)
            return
        }
        
        let ratingRef = db.collection(ratingsCollection).document(ratingDocumentName(userId: userId, songId: song.id))
        let songRef = db.collection(songsCollection).document(String(song.id))
        
        db.runTransaction({ transaction, errorPointer -> Any? in
            // read both documents
            let ratingSnap: DocumentSnapshot
            let songSnap: DocumentSnapshot
            do {
                ratingSnap = try transaction.getDocument(ratingRef)
                songSnap = try transaction.getDocument(songRef)
            } catch let fetchError as NSError {
                errorPointer?.pointee = fetchError
                return nil
            }
            
            // grab user's old song rating, if it exists; otherwise, assign nil
            let oldRating = ratingSnap.data()?["value"] as? Int
            
            // grab sum of all song ratings
            let songRatingTotal = songSnap.data()?["ratingTotal"] as? Int ?? 0
            
            // grab number of times song has been rated
            let songRatingCount = songSnap.data()?["ratingCount"] as? Int ?? 0
            
            var totalChange = 0
            var countChange = 0
            if let oldValue = oldRating, let newValue = value { // changed rating
                totalChange = newValue - oldValue
            } else if let newValue = value { // first rating
                totalChange = newValue
                countChange = 1
            } else if let oldValue = oldRating { // cleared rating
                totalChange = -oldValue
                countChange = -1
            } else {
                return nil
            }
            
            // ensure that we never get a negative value 
            let newTotal = max(0, songRatingTotal + totalChange)
            let newCount = max(0, songRatingCount + countChange)
            
            // save the document data
            transaction.setData([
                "songID": song.id,
                "albumID": song.albumID,
                "title": song.title,
                "ratingTotal": newTotal,
                "ratingCount": newCount
            ], forDocument: songRef, merge: true)

            if let newValue = value {
                transaction.setData([
                    "userID": userId,
                    "songID": song.id,
                    "albumID": song.albumID,
                    "value": newValue,
                    "updatedAt": FieldValue.serverTimestamp(),
                    "title": song.title,
                    "artist": song.artist,
                    "albumTitle": song.albumTitle,
                    "artworkURL": song.artworkURL?.absoluteString ?? ""
                ], forDocument: ratingRef)
            } else {
                transaction.deleteDocument(ratingRef)
            }
            return nil
            
        }, completion: { _, error in
            if let error = error {
                print("saveRating failed: \(error)")
            }
            completion(error == nil)
        })
    }
    
    static func fetchAlbumRating(albumId: Int, completion: @escaping (Double?, Bool) -> Void) {
        db.collection(songsCollection).whereField("albumID", isEqualTo: albumId).getDocuments { snapshot, error in
            guard let snapshot = snapshot, error == nil else {
                // error in Firestore
                completion(nil, true)
                return
            }
            
            // populate song averages
            var songAverages: [Double] = []
            for document in snapshot.documents {
                let total = document.data()["ratingTotal"] as? Int ?? 0
                let count = document.data()["ratingCount"] as? Int ?? 0
                if count > 0 {
                    songAverages.append(Double(total) / Double(count))
                }
            }
            
            // no songs have been rated yet
            if songAverages.isEmpty {
                completion(nil, false)
                return
            }
            
            // calculate album average using individaul song averages
            let albumAverage = songAverages.reduce(0, +) / Double(songAverages.count)
            completion(albumAverage, false)
        }
    }
    
    static func fetchMyRatings(albumId: Int, completion: @escaping ([Int: Int]?) -> Void) {
        // if user is not signed in
        guard let userId = currentUserId() else {
            completion(nil)
            return
        }
        
        db.collection(ratingsCollection).whereField("userID", isEqualTo: userId).whereField("albumID", isEqualTo: albumId).getDocuments { snapshot, error in
            guard let snapshot = snapshot, error == nil else {
                // error in Firestore
                completion(nil)
                return
            }
            
            // go through documents and assign ratings to songs
            var ratings: [Int: Int] = [:]
            for document in snapshot.documents {
                let data = document.data()
                if let songID = data["songID"] as? Int, let value = data["value"] as? Int {
                    ratings[songID] = value
                }
            }
            completion(ratings)
        }
    }
}
