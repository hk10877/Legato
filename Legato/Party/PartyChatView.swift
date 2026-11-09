//
//  PartyChatView.swift
//  Legato
//
//  Created by Kumari, Harshita on 11/6/26.
//

import UIKit
import FirebaseFirestore

final class PartyChatView: UIView, UITableViewDataSource, UITextFieldDelegate {
    private let titleLabel = UILabel()
    private let tableView = UITableView(frame: .zero, style: .plain)
    private let inputField = UITextField()
    private let sendButton = UIButton(type: .system)

    private var messages: [PartyMessage] = []
    private var partyID: String?
    private var listener: ListenerRegistration?

    override init(frame: CGRect) {
        super.init(frame: frame)
        build()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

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

    func stop() {
        listener?.remove()
        listener = nil
    }

    private func build() {
        backgroundColor = PartyStyle.surface
        layer.cornerRadius = 16

        titleLabel.text = "💬 Live Chat"
        titleLabel.font = .preferredFont(forTextStyle: .headline)
        titleLabel.textColor = PartyStyle.ink

        tableView.register(UITableViewCell.self, forCellReuseIdentifier: "ChatCell")
        tableView.dataSource = self
        tableView.backgroundColor = .clear
        tableView.separatorStyle = .none
        tableView.allowsSelection = false
        tableView.keyboardDismissMode = .interactive
        tableView.setContentHuggingPriority(UILayoutPriority(1), for: .vertical)
        tableView.setContentCompressionResistancePriority(UILayoutPriority(1), for: .vertical)
        titleLabel.setContentHuggingPriority(.required, for: .vertical)
        inputField.setContentHuggingPriority(.required, for: .vertical)

        inputField.placeholder = "Say something…"
        inputField.borderStyle = .roundedRect
        inputField.returnKeyType = .send
        inputField.delegate = self

        sendButton.setImage(UIImage(systemName: "paperplane.fill"), for: .normal)
        sendButton.tintColor = PartyStyle.blue
        sendButton.addAction(UIAction { [weak self] _ in self?.send() }, for: .touchUpInside)
        sendButton.setContentHuggingPriority(.required, for: .horizontal)

        let inputRow = UIStackView(arrangedSubviews: [inputField, sendButton])
        inputRow.spacing = 8

        let column = UIStackView(arrangedSubviews: [titleLabel, tableView, inputRow])
        column.axis = .vertical
        column.spacing = 8
        column.translatesAutoresizingMaskIntoConstraints = false
        addSubview(column)
        NSLayoutConstraint.activate([
            column.topAnchor.constraint(equalTo: topAnchor, constant: 12),
            column.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -12),
            column.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 12),
            column.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -12)
        ])
    }

    private func send() {
        let text = (inputField.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty, let partyID else { return }
        PartyService.shared.sendMessage(partyID: partyID, text: text)
        inputField.text = ""
    }

    func textFieldShouldReturn(_ textField: UITextField) -> Bool {
        send()
        return true
    }

    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        messages.count
    }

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
