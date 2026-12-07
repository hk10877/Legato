//
//  UserProfileService.swift
//  Legato
//

import UIKit
import FirebaseAuth
import FirebaseFirestore

// All the Firestore work for the Profile: bio, following, search, recently viewed and ratings
class UserProfileService {

    static let db = Firestore.firestore()
    static let bioLimit = 100

    // The logged-in user's Firebase ID, or "" if nobody is logged in
    static var myUid: String {
        return Auth.auth().currentUser?.uid ?? ""
    }

    // Turns a users document into a UserSummary
    static func summary(from document: DocumentSnapshot) -> UserSummary {
        let userID = document.data()?["userID"] as? String ?? "user"
        return UserSummary(uid: document.documentID, userID: userID)
    }

    // Saves the user ID (and a lowercase copy for searching) so other people can find you
    static func saveMyProfile(userID: String) {
        guard !myUid.isEmpty else {
            return
        }
        let data: [String: Any] = ["userID": userID, "userIDLower": userID.lowercased()]
        db.collection("users").document(myUid).setData(data, merge: true) { error in
            if let error = error {
                print("Save profile error:", error)
            }
        }
    }

    // Gives back your bio and the list of IDs you follow
    static func fetchMyProfile(completion: @escaping (String, [String]) -> Void) {
        guard !myUid.isEmpty else {
            completion("", [])
            return
        }
        db.collection("users").document(myUid).getDocument { snapshot, error in
            if let error = error {
                print("Fetch profile error:", error)
            }
            let bio = snapshot?.data()?["bio"] as? String ?? ""
            let following = snapshot?.data()?["following"] as? [String] ?? []
            completion(bio, following)
        }
    }

    // Saves the bio, trimmed and cut to the limit
    static func saveBio(_ text: String, completion: @escaping (Bool) -> Void) {
        guard !myUid.isEmpty else {
            completion(false)
            return
        }
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        let bio = String(trimmed.prefix(bioLimit))
        db.collection("users").document(myUid).setData(["bio": bio], merge: true) { error in
            if let error = error {
                print("Save bio error:", error)
            }
            completion(error == nil)
        }
    }

    // Adds someone to your following list (never yourself, never twice)
    static func follow(uid: String, completion: @escaping (Bool) -> Void) {
        guard !myUid.isEmpty, !uid.isEmpty, uid != myUid else {
            completion(false)
            return
        }
        let data: [String: Any] = ["following": FieldValue.arrayUnion([uid])]
        db.collection("users").document(myUid).setData(data, merge: true) { error in
            if let error = error {
                print("Follow error:", error)
            }
            completion(error == nil)
        }
    }

    // Removes someone from your following list
    static func unfollow(uid: String, completion: @escaping (Bool) -> Void) {
        guard !myUid.isEmpty, !uid.isEmpty else {
            completion(false)
            return
        }
        let data: [String: Any] = ["following": FieldValue.arrayRemove([uid])]
        db.collection("users").document(myUid).setData(data, merge: true) { error in
            if let error = error {
                print("Unfollow error:", error)
            }
            completion(error == nil)
        }
    }

    // Everyone whose following list includes you
    static func fetchFollowers(completion: @escaping ([UserSummary]) -> Void) {
        guard !myUid.isEmpty else {
            completion([])
            return
        }
        db.collection("users").whereField("following", arrayContains: myUid).limit(to: 30).getDocuments { snapshot, error in
            if let error = error {
                print("Fetch followers error:", error)
            }
            let people = (snapshot?.documents ?? []).map { summary(from: $0) }
            completion(people.sorted { $0.userID.lowercased() < $1.userID.lowercased() })
        }
    }

    // Looks up people by their Firebase IDs (Firestore allows 30 at a time)
    static func fetchUsers(uids: [String], completion: @escaping ([UserSummary]) -> Void) {
        let firstIDs = Array(uids.prefix(30))
        guard !firstIDs.isEmpty else {
            completion([])
            return
        }
        db.collection("users").whereField(FieldPath.documentID(), in: firstIDs).getDocuments { snapshot, error in
            if let error = error {
                print("Fetch users error:", error)
            }
            let people = (snapshot?.documents ?? []).map { summary(from: $0) }
            completion(people.sorted { $0.userID.lowercased() < $1.userID.lowercased() })
        }
    }

    // People whose user ID starts with the text, ignoring capitals (never includes you)
    static func searchUsers(text: String, completion: @escaping ([UserSummary]) -> Void) {
        let search = text.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !search.isEmpty else {
            completion([])
            return
        }
        db.collection("users")
            .whereField("userIDLower", isGreaterThanOrEqualTo: search)
            .whereField("userIDLower", isLessThan: search + "\u{f8ff}")
            .limit(to: 20)
            .getDocuments { snapshot, error in
                if let error = error {
                    print("Search users error:", error)
                }
                let people = (snapshot?.documents ?? []).map { summary(from: $0) }
                completion(people.filter { $0.uid != myUid })
            }
    }

    // Remembers a song you opened on Now Playing, for Recently Viewed
    static func saveRecentlyViewed(song: Song) {
        guard !myUid.isEmpty else {
            return
        }
        let data: [String: Any] = [
            "songID": song.id,
            "albumID": song.albumID,
            "title": song.title,
            "artist": song.artist,
            "viewedAt": FieldValue.serverTimestamp()
        ]
        db.collection("users").document(myUid).collection("listens").document(String(song.id)).setData(data) { error in
            if let error = error {
                print("Save recently viewed error:", error)
            }
        }
    }

    // Your 5 most recently opened songs, newest first
    static func fetchRecentlyViewed(completion: @escaping ([ProfileSong]) -> Void) {
        guard !myUid.isEmpty else {
            completion([])
            return
        }
        db.collection("users").document(myUid).collection("listens")
            .order(by: "viewedAt", descending: true)
            .limit(to: 5)
            .getDocuments { snapshot, error in
                if let error = error {
                    print("Fetch recently viewed error:", error)
                }
                var songs: [ProfileSong] = []
                for document in snapshot?.documents ?? [] {
                    let data = document.data()
                    guard let songID = data["songID"] as? Int, let albumID = data["albumID"] as? Int else {
                        continue
                    }
                    let song = ProfileSong(songID: songID,
                                           albumID: albumID,
                                           title: data["title"] as? String ?? "Song",
                                           artist: data["artist"] as? String ?? "",
                                           ratingValue: nil)
                    songs.append(song)
                }
                completion(songs)
            }
    }

    // Your 5 most recent song ratings, newest first (sorted here so no extra index is needed)
    static func fetchMyRatings(completion: @escaping ([ProfileSong]) -> Void) {
        guard !myUid.isEmpty else {
            completion([])
            return
        }
        db.collection("ratings").whereField("userID", isEqualTo: myUid).getDocuments { snapshot, error in
            if let error = error {
                print("Fetch ratings error:", error)
            }
            var rated: [(date: Date, song: ProfileSong)] = []
            for document in snapshot?.documents ?? [] {
                let data = document.data()
                guard let songID = data["songID"] as? Int,
                      let albumID = data["albumID"] as? Int,
                      let value = data["value"] as? Int else {
                    continue
                }
                let date = (data["updatedAt"] as? Timestamp)?.dateValue() ?? Date.distantPast
                let song = ProfileSong(songID: songID,
                                       albumID: albumID,
                                       title: data["title"] as? String ?? "Song",
                                       artist: data["artist"] as? String ?? "",
                                       ratingValue: value)
                rated.append((date: date, song: song))
            }
            rated.sort { $0.date > $1.date }
            completion(rated.prefix(5).map { $0.song })
        }
    }
    
    // Profile Photo

    // Width and height of the saved photo (kept small so it fits in the users document)
    static let photoSize: CGFloat = 200

    // Crops the photo to a square, shrinks it, and saves it as text in your users document
    static func savePhoto(_ image: UIImage, completion: @escaping (Bool) -> Void) {
        guard !myUid.isEmpty, let data = squarePhoto(image).jpegData(compressionQuality: 0.6) else {
            completion(false)
            return
        }
        let text = data.base64EncodedString()
        db.collection("users").document(myUid).setData(["photo": text], merge: true) { error in
            if let error = error {
                print("Save photo error:", error)
            }
            completion(error == nil)
        }
    }

    // Gives back someone's saved photo as a circle, or nil if they don't have one
    static func fetchPhoto(uid: String, completion: @escaping (UIImage?) -> Void) {
        guard !uid.isEmpty else {
            completion(nil)
            return
        }
        db.collection("users").document(uid).getDocument { snapshot, error in
            if let error = error {
                print("Fetch photo error:", error)
            }
            guard let text = snapshot?.data()?["photo"] as? String,
                  let data = Data(base64Encoded: text),
                  let image = UIImage(data: data) else {
                completion(nil)
                return
            }
            completion(circlePhoto(image))
        }
    }

    // Cuts the middle square out of the photo and shrinks it to photoSize
    static func squarePhoto(_ image: UIImage) -> UIImage {
        let side = min(image.size.width, image.size.height)
        let scale = photoSize / side
        let drawSize = CGSize(width: image.size.width * scale, height: image.size.height * scale)
        let origin = CGPoint(x: (photoSize - drawSize.width) / 2, y: (photoSize - drawSize.height) / 2)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: photoSize, height: photoSize), format: format)
        return renderer.image { _ in
            image.draw(in: CGRect(origin: origin, size: drawSize))
        }
    }

    // Clips a square photo into a circle so it fits the round profile spot
    static func circlePhoto(_ image: UIImage) -> UIImage {
        let rect = CGRect(origin: .zero, size: image.size)
        let renderer = UIGraphicsImageRenderer(size: image.size)
        return renderer.image { _ in
            UIBezierPath(ovalIn: rect).addClip()
            image.draw(in: rect)
        }
    }
}
