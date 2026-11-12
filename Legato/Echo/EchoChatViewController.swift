//
//  EchoChatViewController.swift
//  Legato
//

import UIKit
import FirebaseFirestore

// Live chat between two people who matched on Echo
class EchoChatViewController: UIViewController, UITableViewDataSource, UITextFieldDelegate {

    @IBOutlet weak var tableView: UITableView!
    @IBOutlet weak var messageTextField: UITextField!
    @IBOutlet weak var inputStackView: UIStackView!
    @IBOutlet weak var inputBottomConstraint: NSLayoutConstraint!

    // Set by the screen that opens the chat
    var matchID = ""
    var buddyName = "buddy"

    var messages: [EchoMessage] = []
    var listener: ListenerRegistration?

    // Show the buddy's name at the top
    override func viewDidLoad() {
        super.viewDidLoad()
        title = "@\(buddyName)"
        // Keep the message box just above the keyboard
        inputBottomConstraint.isActive = false
        inputStackView.bottomAnchor.constraint(equalTo: view.keyboardLayoutGuide.topAnchor, constant: -8).isActive = true
    }

    // Start loading messages when the chat opens
    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        guard !matchID.isEmpty, listener == nil else {
            return
        }
        listener = EchoChatService.listenToMessages(matchID: matchID) { messages in
            self.messages = messages
            self.tableView.reloadData()
            if !messages.isEmpty {
                let lastRow = IndexPath(row: messages.count - 1, section: 0)
                self.tableView.scrollToRow(at: lastRow, at: .bottom, animated: true)
            }
        }
    }

    // Stop loading messages when you leave
    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        // Stop listening so reopening the chat doesn't load messages twice
        listener?.remove()
        listener = nil
    }

    // The send button
    @IBAction func sendTapped(_ sender: Any) {
        sendMessage()
    }

    // Pressing Return also sends the message
    func textFieldShouldReturn(_ textField: UITextField) -> Bool {
        sendMessage()
        return true
    }

    // Check the message, then send it
    func sendMessage() {
        let text = (messageTextField.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty, !matchID.isEmpty else {
            return
        }
        guard text.count <= 500 else {
            echoAlert("Message too long", "Keep it to 500 characters or less.")
            return
        }
        messageTextField.text = ""
        EchoChatService.sendMessage(matchID: matchID, text: text) { sent in
            if !sent {
                // Put the text back so it isn't lost
                self.messageTextField.text = text
                self.echoAlert("Message didn't send", "Check your connection and try again.")
            }
        }
    }

    // One row for each message
    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        return messages.count
    }

    // Show who sent the message and what it says
    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let message = messages[indexPath.row]
        let isMine = message.uid == EchoService.uid
        let cell = tableView.dequeueReusableCell(withIdentifier: "MessageCell", for: indexPath)
        var content = cell.defaultContentConfiguration()
        content.text = isMine ? "you" : "@\(message.name)"
        content.textProperties.font = .preferredFont(forTextStyle: .caption1)
        content.textProperties.color = UIColor(named: "LegatoBlue") ?? .systemBlue
        content.secondaryText = message.text
        content.secondaryTextProperties.font = .preferredFont(forTextStyle: .body)
        content.secondaryTextProperties.color = UIColor(named: "LegatoInk") ?? .label
        cell.contentConfiguration = content
        return cell
    }
}
