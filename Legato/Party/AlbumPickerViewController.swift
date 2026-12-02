//
//  AlbumPickerViewController.swift
//  Legato
//
//  Created by Kumari, Harshita on 11/6/26.
//

import UIKit

// The Choose an Album screen. The search bar is made in code.
final class AlbumPickerViewController: UITableViewController, UISearchBarDelegate {
    // Set by HostPartyViewController before this screen opens
    var onPick: ((AlbumResult, [PartyTrack]) -> Void)?

    private let searchController = UISearchController(searchResultsController: nil)
    private var albums: [AlbumResult] = []
    private var searchTask: Task<Void, Never>?

    // Add the search bar and the starting message
    override func viewDidLoad() {
        super.viewDidLoad()
        searchController.searchBar.placeholder = "Search an artist or album"
        searchController.searchBar.delegate = self
        searchController.obscuresBackgroundDuringPresentation = false
        navigationItem.searchController = searchController
        navigationItem.hidesSearchBarWhenScrolling = false

        showMessage("Search for an album or artist to start a party.")
    }

    // Search for albums when you press Search
    func searchBarSearchButtonClicked(_ searchBar: UISearchBar) {
        let term = searchBar.text?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        guard !term.isEmpty else { return }
        searchBar.resignFirstResponder()
        searchTask?.cancel()
        albums = []
        tableView.reloadData()
        showMessage("Searching…")

        searchTask = Task { [weak self] in
            do {
                let results = try await AlbumSearchService.searchAlbums(term: term)
                guard let self, !Task.isCancelled else { return }
                self.albums = results
                self.tableView.reloadData()
                self.showMessage(self.albums.isEmpty ? "No albums found for “\(term)”." : nil)
            } catch {
                self?.showMessage("Search failed. Check your connection and try again.")
            }
        }
    }

    // Show a message in the middle of the table, or hide it
    private func showMessage(_ text: String?) {
        guard let text else {
            tableView.backgroundView = nil
            return
        }
        let label = UILabel()
        label.text = text
        label.numberOfLines = 0
        label.textAlignment = .center
        label.textColor = PartyStyle.muted
        label.font = .preferredFont(forTextStyle: .body)
        label.translatesAutoresizingMaskIntoConstraints = false

        let container = UIView()
        container.addSubview(label)
        NSLayoutConstraint.activate([
            label.centerXAnchor.constraint(equalTo: container.safeAreaLayoutGuide.centerXAnchor),
            label.centerYAnchor.constraint(equalTo: container.safeAreaLayoutGuide.centerYAnchor),
            label.leadingAnchor.constraint(greaterThanOrEqualTo: container.layoutMarginsGuide.leadingAnchor),
            label.trailingAnchor.constraint(lessThanOrEqualTo: container.layoutMarginsGuide.trailingAnchor)
        ])
        tableView.backgroundView = container
    }

    // One row for each album
    override func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        albums.count
    }

    // Show the album name, artist, date and cover
    override func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: "AlbumCell", for: indexPath)
        let album = albums[indexPath.row]
        let date = album.releaseDate.formatted(date: .abbreviated, time: .omitted)

        var content = cell.defaultContentConfiguration()
        content.text = album.title
        content.secondaryText = "\(album.artist) · " + (album.releaseDate > Date() ? "Out \(date)" : "Released \(date)")
        content.secondaryTextProperties.color = PartyStyle.muted
        content.image = UIImage(systemName: "music.note")
        content.imageProperties.maximumSize = CGSize(width: 48, height: 48)
        content.imageProperties.reservedLayoutSize = CGSize(width: 48, height: 48)
        content.imageProperties.cornerRadius = 6
        cell.contentConfiguration = content
        cell.backgroundColor = PartyStyle.surface

        if let url = album.artworkURL {
            Task { [weak cell] in
                guard let image = await ImageLoader.shared.image(for: url),
                      let cell,
                      var updated = cell.contentConfiguration as? UIListContentConfiguration,
                      updated.text == album.title else { return }
                updated.image = image
                cell.contentConfiguration = updated
            }
        }
        return cell
    }

    // Load the album's songs, then go back to the form
    override func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        let album = albums[indexPath.row]
        tableView.isUserInteractionEnabled = false

        Task { [weak self] in
            do {
                let tracks = try await AlbumSearchService.fetchTracks(collectionID: album.collectionID)
                guard let self else { return }
                self.tableView.isUserInteractionEnabled = true
                guard !tracks.isEmpty else {
                    self.showPartyAlert(title: "No previews yet",
                                        message: "Apple hasn't published song previews for this album yet. Try another album.")
                    return
                }
                self.finishPick(album: album, tracks: tracks)
            } catch {
                self?.tableView.isUserInteractionEnabled = true
                self?.showPartyAlert(title: "Couldn't load songs", message: error.localizedDescription)
            }
        }
    }

    // Send the pick and go back, waiting for search to close first
    private func finishPick(album: AlbumResult, tracks: [PartyTrack]) {
        guard searchController.isActive else {
            onPick?(album, tracks)
            navigationController?.popViewController(animated: true)
            return
        }
        // Close the search first, then send the pick and go back
        searchController.dismiss(animated: true) { [weak self] in
            self?.onPick?(album, tracks)
            self?.navigationController?.popViewController(animated: true)
        }
    }
}
