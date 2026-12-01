//
//  HomeViewController.swift
//  Legato
//
//  Created by Niranjan Sharma on 10/21/26.
//

import UIKit

class HomeViewController: UITableViewController {

    // the best rated albums, loaded from the database
    var topRated: [RatedAlbum] = []

    // albums the user listened to recently, Alisha's code fills this
    var recentlyListened: [Album] = []

    // loads the top rated albums each time the screen appears
    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        TopRatedService.fetchTopAlbums(limit: 5) { [weak self] albums in
            self?.topRated = albums
            self?.tableView.reloadData()
        }
    }

    // two sections: top rated and recently listened
    override func numberOfSections(in tableView: UITableView) -> Int {
        return 2
    }

    // gives each section its title
    override func tableView(_ tableView: UITableView, titleForHeaderInSection section: Int) -> String? {
        if section == 0 {
            return "Top Rated"
        }
        return "Recently listened"
    }

    // one row per album, or one row saying the list is empty
    override func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        var count = recentlyListened.count
        if section == 0 {
            count = topRated.count
        }
        if count == 0 {
            return 1
        }
        return count
    }

    // fills in one row
    override func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        var album: Album?
        var average: Double?
        if indexPath.section == 0 && indexPath.row < topRated.count {
            album = topRated[indexPath.row].album
            average = topRated[indexPath.row].average
        } else if indexPath.section == 1 && indexPath.row < recentlyListened.count {
            album = recentlyListened[indexPath.row]
        }

        // no albums in this section, so show the empty row
        guard let album = album,
              let cell = tableView.dequeueReusableCell(withIdentifier: "HomeAlbumCell", for: indexPath) as? HomeAlbumCell else {
            let emptyCell = tableView.dequeueReusableCell(withIdentifier: "EmptyCell", for: indexPath)
            var text = "Nothing here yet"
            if indexPath.section == 0 {
                text = "No ratings yet"
            }
            emptyCell.textLabel?.text = text
            emptyCell.textLabel?.textColor = UIColor(named: "LegatoMuted")
            return emptyCell
        }

        cell.albumID = album.id
        cell.titleLabel.text = album.title
        cell.artistLabel.text = album.artist
        cell.starsLabel.text = starText(average: average)

        // show the placeholder until the cover loads
        cell.coverImageView.image = UIImage(systemName: "music.note")
        cell.coverImageView.contentMode = .center
        MusicSearchService.loadImage(url: album.artworkURL) { image in
            // skip if this row was reused for another album
            if let image = image, cell.albumID == album.id {
                cell.coverImageView.image = image
                cell.coverImageView.contentMode = .scaleAspectFill
                cell.coverImageView.clipsToBounds = true
            }
        }
        return cell
    }

    // turns an average out of 10 into stars like "★★★★☆ 4.2"
    func starText(average: Double?) -> String {
        guard let average = average else {
            return ""
        }
        let outOfFive = average / 2
        let filled = min(5, max(0, Int(outOfFive.rounded())))
        let stars = String(repeating: "★", count: filled) + String(repeating: "☆", count: 5 - filled)
        return stars + " " + String(format: "%.1f", outOfFive)
    }

    // opens the album for the tapped row
    override func prepare(for segue: UIStoryboardSegue, sender: Any?) {
        guard segue.identifier == "showAlbum",
              let albumPage = segue.destination as? AlbumViewController,
              let indexPath = tableView.indexPathForSelectedRow else {
            return
        }
        if indexPath.section == 0 && indexPath.row < topRated.count {
            albumPage.albumID = topRated[indexPath.row].album.id
        } else if indexPath.section == 1 && indexPath.row < recentlyListened.count {
            albumPage.albumID = recentlyListened[indexPath.row].id
        }
    }
}
