//
//  CommentsViewController.swift
//  Legato
//

import UIKit

class CommentsViewController: UITableViewController {

    @IBOutlet weak var coverImageView: UIImageView!
    @IBOutlet weak var titleLabel: UILabel!
    @IBOutlet weak var subtitleLabel: UILabel!
    @IBOutlet weak var commentTextField: UITextField!

    // The album these comments belong to, set by the Album page
    var album: Album?

    override func viewDidLoad() {
        super.viewDidLoad()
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

    // Saving comments comes later with Firestore; for now this just clears the box
    @IBAction func sendTapped(_ sender: Any) {
        let text = (commentTextField.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else {
            return
        }
        commentTextField.text = ""
        commentTextField.resignFirstResponder()
    }
}
