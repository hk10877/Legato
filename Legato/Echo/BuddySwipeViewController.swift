import UIKit
import CoreLocation

// Find a Buddy screen. The card and buttons are in Echo.storyboard.
class BuddySwipeViewController: UIViewController {

    // Connected to views in Echo.storyboard
    @IBOutlet weak var card: UIView!
    @IBOutlet weak var nameLabel: UILabel!
    @IBOutlet weak var infoLabel: UILabel!
    @IBOutlet weak var emptyLabel: UILabel!
    @IBOutlet weak var buttonsStackView: UIStackView!

    // Set by EchoViewController before this screen opens
    var concert: EchoConcert!
    var location: CLLocation!
    var buddies: [EchoBuddy] = []

    override func viewDidLoad() {
        super.viewDidLoad()
        // Border color can't be set on the layer in the storyboard
        card.layer.borderColor = UIColor(named: "LegatoBlue")?.cgColor

        EchoService.fetchBuddies(for: concert, near: location) { list in
            self.buddies = list
            self.showNext()
        }
    }

    // Show the next buddy, or a message when there is nobody left
    func showNext() {
        card.transform = .identity
        let hasBuddy = !buddies.isEmpty
        card.isHidden = !hasBuddy
        buttonsStackView.isHidden = !hasBuddy
        emptyLabel.isHidden = hasBuddy

        guard let buddy = buddies.first else {
            emptyLabel.text = "No more buddies nearby for \(concert.name) yet.\nCheck back closer to the show!"
            return
        }
        nameLabel.text = "@\(buddy.username)"
        infoLabel.text = String(format: "%.1f mi away\nAlso going to %@", buddy.miles, concert.name)
    }

    // PASS and LIKE buttons from the storyboard
    @IBAction func passTapped(_ sender: Any) {
        swipe(liked: false)
    }

    @IBAction func likeTapped(_ sender: Any) {
        swipe(liked: true)
    }

    // Dragging the card (the pan gesture is added in the storyboard)
    @IBAction func dragged(_ gesture: UIPanGestureRecognizer) {
        let x = gesture.translation(in: view).x
        switch gesture.state {
        case .changed:
            card.transform = CGAffineTransform(translationX: x, y: 0).rotated(by: x / 1000)
        case .ended:
            if abs(x) > 120 {
                swipe(liked: x > 0)
            } else {
                UIView.animate(withDuration: 0.2) { self.card.transform = .identity }
            }
        case .cancelled, .failed:
            // iOS stopped the drag (for example a call came in), so put the card back
            UIView.animate(withDuration: 0.2) { self.card.transform = .identity }
        default:
            break
        }
    }

    func swipe(liked: Bool) {
        guard let buddy = buddies.first else { return }
        // Remove now and block taps so a double tap can't remove from an empty list
        buddies.removeFirst()
        view.isUserInteractionEnabled = false

        UIView.animate(withDuration: 0.25, animations: {
            self.card.transform = CGAffineTransform(translationX: liked ? 500 : -500, y: 0).rotated(by: liked ? 0.3 : -0.3)
        }, completion: { _ in
            self.view.isUserInteractionEnabled = true
            self.showNext()
        })

        EchoService.swipe(buddy, liked: liked, concert: concert) { isMatch in
            guard isMatch else { return }
            // Show the "It's a match!" pop-up (segue "showMatch")
            self.performSegue(withIdentifier: "showMatch", sender: buddy)
        }
    }

    // Passes the buddy to the match pop-up or to the chat screen
    override func prepare(for segue: UIStoryboardSegue, sender: Any?) {
        guard let buddy = sender as? EchoBuddy else { return }
        if segue.identifier == "showMatch", let matchScreen = segue.destination as? EchoMatchViewController {
            matchScreen.buddyName = buddy.username
            // "Send Message" on the match screen opens the chat from here
            matchScreen.onSendMessage = { self.performSegue(withIdentifier: "showChat", sender: buddy) }
        } else if segue.identifier == "showChat", let chat = segue.destination as? EchoChatViewController {
            chat.matchID = EchoChatService.matchID(concertId: concert.id, buddyUid: buddy.uid)
            chat.buddyName = buddy.username
        }
    }
}
