//
//  CommentsViewController.swift
//  Legato
//

import UIKit
import FirebaseFirestore

// Shows the comments on an album and lets you add one
class CommentsViewController: UIViewController, UITableViewDataSource, UITextFieldDelegate {

    @IBOutlet weak var coverImageView: UIImageView!
    @IBOutlet weak var titleLabel: UILabel!
    @IBOutlet weak var subtitleLabel: UILabel!
    @IBOutlet weak var tableView: UITableView!
    @IBOutlet weak var commentTextField: UITextField!
    @IBOutlet weak var inputStackView: UIStackView!
    @IBOutlet weak var inputBottomConstraint: NSLayoutConstraint!

    // The album these comments belong to, set by the Album page
    var album: Album?

    // The comments on screen and the live listener
    var comments: [AlbumComment] = []
    var listener: ListenerRegistration?

    // Show the album at the top and set up the comment box
    override func viewDidLoad() {
        super.viewDidLoad()
        // Keep the comment box just above the keyboard
        inputBottomConstraint.isActive = false
        inputStackView.bottomAnchor.constraint(equalTo: view.keyboardLayoutGuide.topAnchor, constant: -8).isActive = true
        guard let album = album else {
            return
        }
        titleLabel.text = album.title
        subtitleLabel.text = album.artist
        MusicSearchService.loadImage(url: album.artworkURL) { image in
            if let image = image {
                self.coverImageView.image = image
                self.coverImageView.contentMode = .scaleAspectFill
            }
        }
    }

    // Start loading comments when the page opens
    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        guard let album = album, listener == nil else {
            return
        }
        listener = CommentService.listen(albumID: album.id) { comments in
            self.comments = comments
            self.tableView.reloadData()
        }
    }

    // Stop loading comments when you leave
    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        // Stop listening so reopening the page doesn't load comments twice
        listener?.remove()
        listener = nil
    }

    // The send button
    @IBAction func sendTapped(_ sender: Any) {
        sendComment()
    }

    // Pressing Return also sends the comment
    func textFieldShouldReturn(_ textField: UITextField) -> Bool {
        sendComment()
        return true
    }

    // Check the comment, then send it
    func sendComment() {
        let text = (commentTextField.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty, let album = album else {
            return
        }
        guard text.count <= CommentService.maxLength else {
            commentAlert("Comment too long", "Keep it to \(CommentService.maxLength) characters or less.")
            return
        }
        commentTextField.text = ""
        CommentService.post(albumID: album.id, text: text) { sent in
            if !sent {
                // Put the text back so it isn't lost
                self.commentTextField.text = text
                self.commentAlert("Comment didn't send", "Check your connection and try again.")
            }
        }
    }

    // Shows a small message with an OK button
    func commentAlert(_ title: String, _ message: String) {
        let alert = UIAlertController(title: title, message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "OK", style: .default))
        present(alert, animated: true)
    }

    // One row for each comment, or one row saying there are none
    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        return max(comments.count, 1)
    }

    // Show what the comment says, who wrote it, and the date
    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        if comments.isEmpty {
            let emptyCell = tableView.dequeueReusableCell(withIdentifier: "EmptyCell", for: indexPath)
            var emptyContent = emptyCell.defaultContentConfiguration()
            emptyContent.text = "No comments yet. Be the first!"
            emptyContent.textProperties.color = UIColor(named: "LegatoMuted") ?? .secondaryLabel
            emptyContent.textProperties.alignment = .center
            emptyCell.contentConfiguration = emptyContent
            return emptyCell
        }
        let comment = comments[indexPath.row]
        let formatter = DateFormatter()
        formatter.dateFormat = "MMM d"
        let cell = tableView.dequeueReusableCell(withIdentifier: "CommentCell", for: indexPath)
        var content = cell.defaultContentConfiguration()
        content.text = comment.text
        content.textProperties.color = UIColor(named: "LegatoInk") ?? .label
        content.secondaryText = "@\(comment.userID) · \(formatter.string(from: comment.createdAt))"
        content.secondaryTextProperties.color = UIColor(named: "LegatoMuted") ?? .secondaryLabel
        cell.contentConfiguration = content
        return cell
    }
}
