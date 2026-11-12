//
//  EchoMatchesViewController.swift
//  Legato
//

import UIKit

// Shows everyone you matched with. Tap one to open the chat.
class EchoMatchesViewController: UITableViewController {

    var matches: [EchoMatch] = []

    // Load your matches every time this screen shows
    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        EchoChatService.fetchMatches { matches in
            self.matches = matches
            self.tableView.reloadData()
        }
    }

    // One row for each match
    override func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        // One row for the "no matches" message when the list is empty
        if matches.isEmpty {
            return 1
        }
        return matches.count
    }

    // Show the buddy and the concert, or the empty message
    override func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        if matches.isEmpty {
            let cell = tableView.dequeueReusableCell(withIdentifier: "EmptyCell", for: indexPath)
            var content = cell.defaultContentConfiguration()
            content.text = "No matches yet. Like someone on Find a Buddy!"
            content.textProperties.color = UIColor(named: "LegatoMuted") ?? .secondaryLabel
            cell.contentConfiguration = content
            return cell
        }
        let match = matches[indexPath.row]
        let cell = tableView.dequeueReusableCell(withIdentifier: "MatchCell", for: indexPath)
        var content = cell.defaultContentConfiguration()
        content.text = "@\(match.buddyName)"
        content.textProperties.color = UIColor(named: "LegatoInk") ?? .label
        content.secondaryText = match.concertName
        content.secondaryTextProperties.color = UIColor(named: "LegatoMuted") ?? .secondaryLabel
        cell.contentConfiguration = content
        return cell
    }

    // Tell the chat screen which match to open
    override func prepare(for segue: UIStoryboardSegue, sender: Any?) {
        guard segue.identifier == "showChat",
              let chat = segue.destination as? EchoChatViewController,
              let cell = sender as? UITableViewCell,
              let indexPath = tableView.indexPath(for: cell),
              indexPath.row < matches.count else {
            return
        }
        let match = matches[indexPath.row]
        chat.matchID = match.id
        chat.buddyName = match.buddyName
    }
}
