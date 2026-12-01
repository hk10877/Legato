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

    // albums the user listened to recently
    var recentlyListened: [Album] = []

    // loads the top rated and recently listened albums each time the screen appears
    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        TopRatedService.fetchTopAlbums(limit: 5) { [weak self] albums in
            self?.topRated = albums
            self?.tableView.reloadData()
        }
        RecentlyListenedService.fetchRecentAlbums(limit: 5) { [weak self] albums in
            self?.recentlyListened = albums
            self?.tableView.reloadData()
        }
    }

    // two sections: top rated and recently listened
    override func numberOfSections(in tableView: UITableView) -> Int {
        return 2
    }

    // gives each section its title
    // draws each section title, lined up with the edge of the cards
    override func tableView(_ tableView: UITableView, viewForHeaderInSection section: Int) -> UIView? {
        let container = UIView()
        let label = UILabel()
        label.translatesAutoresizingMaskIntoConstraints = false
        label.text = section == 0 ? "Top Rated" : "Recently listened"
        label.font = UIFont.systemFont(ofSize: 20, weight: .semibold)
        label.textColor = UIColor(named: "LegatoMuted")
        container.addSubview(label)

        // the first section gets extra space above it, so it does not crowd the Home title
        let spaceAbove: CGFloat = section == 0 ? 20 : 12
        NSLayoutConstraint.activate([
            label.leadingAnchor.constraint(equalTo: container.leadingAnchor, constant: 12),
            label.trailingAnchor.constraint(lessThanOrEqualTo: container.trailingAnchor, constant: -20),
            label.topAnchor.constraint(equalTo: container.topAnchor, constant: spaceAbove),
            label.bottomAnchor.constraint(equalTo: container.bottomAnchor, constant: -8)
        ])
        return container
    }

    // room for the title plus the space around it
    override func tableView(_ tableView: UITableView, heightForHeaderInSection section: Int) -> CGFloat {
        return section == 0 ? 56 : 46
    }
    
    override func tableView(_ tableView: UITableView, heightForFooterInSection section: Int) -> CGFloat {
        return 32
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
