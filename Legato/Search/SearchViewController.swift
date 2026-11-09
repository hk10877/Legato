//
//  SearchViewController.swift
//  Legato
//

import UIKit

class SearchViewController: UITableViewController, UISearchBarDelegate {

    let searchController = UISearchController(searchResultsController: nil)
    var albums: [Album] = []
    var songs: [Song] = []
    var currentTerm = ""
    var isSearching = false
    var searchFailed = false

    // True when the Albums tab is picked, false for Songs
    var showingAlbums: Bool {
        return searchController.searchBar.selectedScopeButtonIndex == 0
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        searchController.searchBar.placeholder = "Search for an album, song or artist"
        searchController.searchBar.delegate = self
        searchController.obscuresBackgroundDuringPresentation = false
        // Albums and Songs tabs that always show under the search bar
        searchController.searchBar.scopeButtonTitles = ["Albums", "Songs"]
        searchController.automaticallyShowsScopeBar = false
        searchController.searchBar.showsScopeBar = true
        navigationItem.searchController = searchController
        navigationItem.hidesSearchBarWhenScrolling = false
        showResultsMessage()
    }

    // Runs when the user switches between the Albums and Songs tabs
    func searchBar(_ searchBar: UISearchBar, selectedScopeButtonIndexDidChange selectedScope: Int) {
        tableView.reloadData()
        showResultsMessage()
    }

    // Runs when the user taps Search on the keyboard
    func searchBarSearchButtonClicked(_ searchBar: UISearchBar) {
        let term = (searchBar.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        guard !term.isEmpty else {
            return
        }
        searchBar.resignFirstResponder()
        currentTerm = term
        isSearching = true
        searchFailed = false
        albums = []
        songs = []
        tableView.reloadData()
        showResultsMessage()
        MusicSearchService.searchAlbums(term: term) { foundAlbums in
            // Ignores old results if the user has already searched for something else
            guard term == self.currentTerm else {
                return
            }
            MusicSearchService.searchSongs(term: term) { foundSongs in
                guard term == self.currentTerm else {
                    return
                }
                self.isSearching = false
                if let foundAlbums = foundAlbums, let foundSongs = foundSongs {
                    self.albums = foundAlbums
                    self.songs = foundSongs
                } else {
                    self.searchFailed = true
                }
                self.tableView.reloadData()
                self.showResultsMessage()
            }
        }
    }

    // Picks the right message for the current tab, or none when there are results to show
    func showResultsMessage() {
        if currentTerm.isEmpty {
            showMessage("Search for an album, song or artist")
        } else if isSearching {
            showMessage("Searching…")
        } else if searchFailed {
            showMessage("Search failed. Check your connection.")
        } else if showingAlbums && albums.isEmpty {
            showMessage("No albums found")
        } else if !showingAlbums && songs.isEmpty {
            showMessage("No songs found")
        } else {
            showMessage(nil)
        }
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

    // Shows only the list for the picked tab
    override func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        if showingAlbums {
            return albums.count
        }
        return songs.count
    }

    override func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        if showingAlbums {
            let album = albums[indexPath.row]
            let cell = tableView.dequeueReusableCell(withIdentifier: "AlbumResultCell", for: indexPath)
            fillCell(cell,
                     title: album.title,
                     subtitle: "\(album.artist) · \(album.year)",
                     artworkURL: album.artworkURL,
                     indexPath: indexPath)
            return cell
        }
        let song = songs[indexPath.row]
        let cell = tableView.dequeueReusableCell(withIdentifier: "SongResultCell", for: indexPath)
        fillCell(cell,
                 title: song.title,
                 subtitle: "\(song.artist) · \(song.albumTitle)",
                 artworkURL: song.artworkURL,
                 indexPath: indexPath)
        return cell
    }

    // Fills in a result row, then loads its cover in the background
    func fillCell(_ cell: UITableViewCell, title: String, subtitle: String, artworkURL: URL?, indexPath: IndexPath) {
        var content = cell.defaultContentConfiguration()
        content.text = title
        content.secondaryText = subtitle
        content.secondaryTextProperties.color = UIColor(named: "LegatoMuted") ?? .secondaryLabel
        content.image = UIImage(systemName: "music.note")
        content.imageProperties.tintColor = UIColor(named: "LegatoBlue")
        content.imageProperties.maximumSize = CGSize(width: 48, height: 48)
        content.imageProperties.reservedLayoutSize = CGSize(width: 48, height: 48)
        content.imageProperties.cornerRadius = 6
        cell.contentConfiguration = content
        MusicSearchService.loadImage(url: artworkURL) { image in
            // Only sets the cover if the row still shows the same result after scrolling
            guard let image = image,
                  self.tableView.indexPath(for: cell) == indexPath,
                  let current = cell.contentConfiguration as? UIListContentConfiguration,
                  current.text == title else {
                return
            }
            content.image = image
            cell.contentConfiguration = content
        }
    }

    // Passes the tapped album or song's Apple IDs to the next page
    override func prepare(for segue: UIStoryboardSegue, sender: Any?) {
        guard let indexPath = tableView.indexPathForSelectedRow else {
            return
        }
        if segue.identifier == "showAlbum", let albumPage = segue.destination as? AlbumViewController {
            albumPage.albumID = albums[indexPath.row].id
        } else if segue.identifier == "showNowPlaying", let nowPlaying = segue.destination as? NowPlayingViewController {
            let song = songs[indexPath.row]
            nowPlaying.songID = song.id
            nowPlaying.albumID = song.albumID
        }
    }
}
