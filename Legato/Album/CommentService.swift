//
//  CommentService.swift
//  Legato
//

import FirebaseAuth
import FirebaseFirestore

// Loads and saves the comments on an album
class CommentService {

    // The most characters one comment can have
    static let maxLength = 300

    // The one shared database
    static let db = Firestore.firestore()

    // Gets the comments, newest first, and updates when a new one comes in
    static func listen(albumID: Int, onChange: @escaping ([AlbumComment]) -> Void) -> ListenerRegistration {
        return db.collection("albums").document(String(albumID)).collection("comments")
            .order(by: "createdAt", descending: true)
            .addSnapshotListener { snapshot, error in
                if let error = error {
                    print("Comments error:", error)
                }
                var comments: [AlbumComment] = []
                for document in snapshot?.documents ?? [] {
                    let data = document.data()
                    // A comment that is still saving has no time yet, so use now
                    let createdAt = (data["createdAt"] as? Timestamp)?.dateValue() ?? Date()
                    let comment = AlbumComment(userID: data["userID"] as? String ?? "user",
                                               text: data["text"] as? String ?? "",
                                               createdAt: createdAt)
                    comments.append(comment)
                }
                onChange(comments)
            }
    }

    // Saves one comment and tells you if it worked
    static func post(albumID: Int, text: String, completion: @escaping (Bool) -> Void) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, trimmed.count <= maxLength, let user = Auth.auth().currentUser else {
            completion(false)
            return
        }
        let data: [String: Any] = [
            "uid": user.uid,
            "userID": user.displayName ?? "user",
            "text": trimmed,
            "createdAt": FieldValue.serverTimestamp()
        ]
        db.collection("albums").document(String(albumID)).collection("comments").addDocument(data: data) { error in
            if let error = error {
                print("Comment send error:", error)
            }
            completion(error == nil)
        }
    }
}
