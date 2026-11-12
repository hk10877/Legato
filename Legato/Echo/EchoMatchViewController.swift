//
//  EchoMatchViewController.swift
//  Legato
//

import UIKit

// Pop-up shown when two people like each other on Find a Buddy
class EchoMatchViewController: UIViewController {

    @IBOutlet weak var subtitleLabel: UILabel!

    // Set by BuddySwipeViewController before this screen opens
    var buddyName = ""
    var onSendMessage: (() -> Void)?

    // Show the buddy's name
    override func viewDidLoad() {
        super.viewDidLoad()
        subtitleLabel.text = "You and @\(buddyName) ECHOED!"
    }

    // Close this pop-up, then open the chat
    @IBAction func sendMessageTapped(_ sender: Any) {
        dismiss(animated: true) {
            self.onSendMessage?()
        }
    }

    // Close this pop-up and keep swiping
    @IBAction func keepSwipingTapped(_ sender: Any) {
        dismiss(animated: true)
    }
}
