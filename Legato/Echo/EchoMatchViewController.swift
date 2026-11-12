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

    override func viewDidLoad() {
        super.viewDidLoad()
        subtitleLabel.text = "You and @\(buddyName) ECHOED!"
    }

    @IBAction func sendMessageTapped(_ sender: Any) {
        dismiss(animated: true) {
            self.onSendMessage?()
        }
    }

    @IBAction func keepSwipingTapped(_ sender: Any) {
        dismiss(animated: true)
    }
}
