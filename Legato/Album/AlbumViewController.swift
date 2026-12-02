//
//  AlbumViewController.swift
//  Legato
//

import UIKit

class AlbumViewController: UITableViewController {

    @IBOutlet weak var coverImageView: UIImageView!
    @IBOutlet weak var titleLabel: UILabel!
    @IBOutlet weak var subtitleLabel: UILabel!
    @IBOutlet weak var ratingLabel: UILabel!

    // Set by the page that opens this one
    var albumID: Int?
    var album: Album?
    var songs: [Song] = []
    var myRatings: [Int: Int] = [:] // user's song ratings for this album, by songID

    override func viewDidLoad() {
        super.viewDidLoad()
        titleLabel.text = ""
        subtitleLabel.text = ""
        ratingLabel.text = "No ratings yet"
        // Comments stay off until the album has loaded
        navigationItem.rightBarButtonItem?.isEnabled = false
        guard let albumID = albumID else {
            showMessage("Couldn't load this album.")
            return
        }
        showMessage("Loading…")
        MusicSearchService.fetchAlbum(albumID: albumID) { album, songs in
            guard let album = album else {
                self.showMessage("Couldn't load this album.")
                return
            }
            self.album = album
            self.songs = songs
            self.titleLabel.text = album.title
            self.subtitleLabel.text = "\(album.artist) · \(album.year)"
            self.navigationItem.rightBarButtonItem?.isEnabled = true
            self.showMessage(nil)
            self.tableView.reloadData()
            MusicSearchService.loadImage(url: album.artworkURL) { image in
                if let image = image {
                    self.coverImageView.image = image
                    self.coverImageView.contentMode = .scaleAspectFill
                }
            }
        }
    }

    // Reloads the stars every time the page shows, so a new rating appears after going back
    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        loadRatings()
    }

    // Shows a message in the middle of the table, or removes it when given nil
    func showMessage(_ text: String?) {
        guard let text = text else {
            tableView.backgroundView = nil
            return
        }
        let label = UILabel()
        label.text = text
        label.textAlignment = .center
        label.numberOfLines = 0
        label.textColor = UIColor(named: "LegatoMuted")
        tableView.backgroundView = label
    }

    override func numberOfSections(in tableView: UITableView) -> Int {
        return 1
    }

    override func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        return songs.count
    }

    override func tableView(_ tableView: UITableView, titleForHeaderInSection section: Int) -> String? {
        if songs.isEmpty {
            return nil
        }
        return "Tracks"
    }

    // Each row shows the track number and title, with the song length on the right
    override func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: "TrackCell", for: indexPath)
        let song = songs[indexPath.row]
        var content = UIListContentConfiguration.valueCell()
        content.text = "\(song.trackNumber). \(song.title)"
        if let value = myRatings[song.id] {
            content.secondaryText = "★ \(RatingService.convertStarText(fromHalfStars: Double(value))) \(song.lengthText)"
        } else {
            content.secondaryText = song.lengthText
        }
        cell.contentConfiguration = content
        return cell
    }

    // Passes the tapped song to Now Playing, or this album to Comments
    override func prepare(for segue: UIStoryboardSegue, sender: Any?) {
        if segue.identifier == "showNowPlaying",
           let nowPlaying = segue.destination as? NowPlayingViewController,
           let indexPath = tableView.indexPathForSelectedRow {
            nowPlaying.songID = songs[indexPath.row].id
            nowPlaying.albumID = albumID
        } else if segue.identifier == "showComments", let comments = segue.destination as? CommentsViewController {
            comments.album = album
        }
    }
    
    func loadRatings() {
        guard let albumID = albumID else {
            return
        }
        RatingService.fetchMyRatings(albumId: albumID) { ratings in
            self.myRatings = ratings ?? [:]
            self.tableView.reloadData()
        }
        RatingService.fetchAlbumRating(albumId: albumID) { average, failed in
            if let average = average {
                self.ratingLabel.text = "\(RatingService.convertStarText(fromHalfStars: average)) average"
            } else if failed {
                self.ratingLabel.text = "Ratings unavailable"
            } else {
                self.ratingLabel.text = "No ratings yet"
            }
        }
    }
}
