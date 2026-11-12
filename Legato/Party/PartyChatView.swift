//
//  PartyChatView.swift
//  Legato
//
//  Created by Kumari, Harshita on 11/6/26.
//

import UIKit
import FirebaseFirestore

// The chat box inside the Party Room
final class PartyChatView: UIView, UITableViewDataSource, UITextFieldDelegate {
    // Connected to views in Party.storyboard
    @IBOutlet weak var tableView: UITableView!
    @IBOutlet weak var inputField: UITextField!

    private var messages: [PartyMessage] = []
    private var partyID: String?
    private var listener: ListenerRegistration?

    // Start loading messages for this party
    func configure(partyID: String) {
        self.partyID = partyID
        listener?.remove()
        listener = PartyService.shared.listenToMessages(partyID: partyID) { [weak self] messages in
            guard let self else { return }
            self.messages = messages
            self.tableView.reloadData()
            if !messages.isEmpty {
                self.tableView.scrollToRow(at: IndexPath(row: messages.count - 1, section: 0), at: .bottom, animated: true)
            }
        }
    }

    // Stop loading messages
    func stop() {
        listener?.remove()
        listener = nil
    }

    // The send button
    @IBAction func sendTapped(_ sender: Any) {
        send()
    }

    // Send the typed message
    private func send() {
        let text = (inputField.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty, let partyID else { return }
        PartyService.shared.sendMessage(partyID: partyID, text: text)
        inputField.text = ""
    }

    // Pressing Return also sends the message
    func textFieldShouldReturn(_ textField: UITextField) -> Bool {
        send()
        return true
    }

    // One row for each message
    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        messages.count
    }

    // Show who sent the message and what it says
    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: "ChatCell", for: indexPath)
        let message = messages[indexPath.row]
        let isMine = message.uid == PartyService.shared.currentUid

        var content = cell.defaultContentConfiguration()
        content.image = UIImage(systemName: "person.circle.fill")
        content.imageProperties.tintColor = isMine ? PartyStyle.blue : PartyStyle.muted
        content.text = isMine ? "you" : "@\(message.name)"
        content.textProperties.font = .preferredFont(forTextStyle: .caption1)
        content.textProperties.color = PartyStyle.blue
        content.secondaryText = message.text
        content.secondaryTextProperties.font = .preferredFont(forTextStyle: .body)
        content.secondaryTextProperties.color = PartyStyle.ink
        cell.contentConfiguration = content
        cell.backgroundColor = .clear
        return cell
    }
}
