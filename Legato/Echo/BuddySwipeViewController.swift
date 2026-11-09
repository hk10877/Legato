import UIKit
import CoreLocation

class BuddySwipeViewController: UIViewController {

    let concert: EchoConcert
    let location: CLLocation
    var buddies: [EchoBuddy] = []

    let card = UIView()
    let nameLabel = UILabel()
    let infoLabel = UILabel()
    let emptyLabel = UILabel()
    var buttons = UIStackView()

    init(concert: EchoConcert, location: CLLocation) {
        self.concert = concert
        self.location = location
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "Find a Buddy"
        navigationItem.largeTitleDisplayMode = .never
        view.backgroundColor = UIColor(named: "LegatoCream")
        buildUI()

        EchoService.fetchBuddies(for: concert, near: location) { list in
            self.buddies = list
            self.showNext()
        }
    }

    func buildUI() {
        let avatar = UIImageView(image: UIImage(systemName: "person.crop.circle.fill"))
        avatar.tintColor = UIColor(named: "LegatoBlue")
        avatar.contentMode = .scaleAspectFit
        avatar.heightAnchor.constraint(equalToConstant: 120).isActive = true

        nameLabel.font = .boldSystemFont(ofSize: 26)
        nameLabel.textColor = UIColor(named: "LegatoInk")
        infoLabel.textColor = UIColor(named: "LegatoMuted")
        infoLabel.numberOfLines = 0
        [nameLabel, infoLabel].forEach { $0.textAlignment = .center }

        let cardStack = UIStackView(arrangedSubviews: [avatar, nameLabel, infoLabel])
        cardStack.axis = .vertical
        cardStack.spacing = 12
        cardStack.translatesAutoresizingMaskIntoConstraints = false
        card.addSubview(cardStack)

        card.backgroundColor = UIColor(named: "LegatoBlue")?.withAlphaComponent(0.15)
        card.layer.cornerRadius = 24
        card.layer.borderWidth = 2
        card.layer.borderColor = UIColor(named: "LegatoBlue")?.cgColor
        card.isHidden = true
        card.addGestureRecognizer(UIPanGestureRecognizer(target: self, action: #selector(dragged)))
        card.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(card)

        let pass = echoButton("PASS", filled: false) { self.swipe(liked: false) }
        let like = echoButton("LIKE", filled: true) { self.swipe(liked: true) }
        buttons = UIStackView(arrangedSubviews: [pass, like])
        buttons.spacing = 20
        buttons.distribution = .fillEqually
        buttons.isHidden = true
        buttons.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(buttons)

        emptyLabel.text = "Finding buddies…"
        emptyLabel.textColor = UIColor(named: "LegatoMuted")
        emptyLabel.textAlignment = .center
        emptyLabel.numberOfLines = 0
        emptyLabel.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(emptyLabel)

        NSLayoutConstraint.activate([
            card.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 24),
            card.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 32),
            card.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -32),
            card.heightAnchor.constraint(equalToConstant: 380),
            cardStack.centerYAnchor.constraint(equalTo: card.centerYAnchor),
            cardStack.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 20),
            cardStack.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -20),

            buttons.topAnchor.constraint(equalTo: card.bottomAnchor, constant: 32),
            buttons.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 32),
            buttons.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -32),

            emptyLabel.centerYAnchor.constraint(equalTo: view.centerYAnchor),
            emptyLabel.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 32),
            emptyLabel.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -32)
        ])
    }

    func showNext() {
        card.transform = .identity
        let hasBuddy = !buddies.isEmpty
        card.isHidden = !hasBuddy
        buttons.isHidden = !hasBuddy
        emptyLabel.isHidden = hasBuddy

        guard let buddy = buddies.first else {
            emptyLabel.text = "No more buddies nearby for \(concert.name) yet.\nCheck back closer to the show!"
            return
        }
        nameLabel.text = "@\(buddy.username)"
        infoLabel.text = String(format: "%.1f mi away\nAlso going to %@", buddy.miles, concert.name)
    }

    @objc func dragged(_ gesture: UIPanGestureRecognizer) {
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
            let match = EchoMatchViewController(buddy: buddy) { self.openChat(with: buddy) }
            self.present(match, animated: true)
        }
    }

    func openChat(with buddy: EchoBuddy) {
        let storyboard = UIStoryboard(name: "EchoChat", bundle: nil)
        guard let chat = storyboard.instantiateViewController(withIdentifier: "EchoChatViewController") as? EchoChatViewController else {
            return
        }
        chat.matchID = EchoChatService.matchID(concertId: concert.id, buddyUid: buddy.uid)
        chat.buddyName = buddy.username
        navigationController?.pushViewController(chat, animated: true)
    }
}

class EchoMatchViewController: UIViewController {

    let buddy: EchoBuddy
    let onSendMessage: () -> Void

    init(buddy: EchoBuddy, onSendMessage: @escaping () -> Void) {
        self.buddy = buddy
        self.onSendMessage = onSendMessage
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = UIColor(named: "LegatoCream")

        let title = UILabel()
        title.text = "It's a match!"
        title.font = .boldSystemFont(ofSize: 34)
        title.textColor = UIColor(named: "LegatoInk")

        let icon = UIImageView(image: UIImage(systemName: "person.2.circle.fill"))
        icon.tintColor = UIColor(named: "LegatoBlue")
        icon.contentMode = .scaleAspectFit
        icon.heightAnchor.constraint(equalToConstant: 140).isActive = true

        let subtitle = UILabel()
        subtitle.text = "You and @\(buddy.username) ECHOED!"
        subtitle.font = .systemFont(ofSize: 20, weight: .semibold)
        subtitle.textColor = UIColor(named: "LegatoInk")
        subtitle.numberOfLines = 0
        [title, subtitle].forEach { $0.textAlignment = .center }

        let send = echoButton("Send Message", filled: true) {
            self.dismiss(animated: true) { self.onSendMessage() }
        }
        let keep = echoButton("Keep Swiping", filled: false) {
            self.dismiss(animated: true)
        }

        let stack = UIStackView(arrangedSubviews: [title, icon, subtitle, send, keep])
        stack.axis = .vertical
        stack.spacing = 20
        stack.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.centerYAnchor.constraint(equalTo: view.centerYAnchor),
            stack.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 32),
            stack.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -32)
        ])
    }
}
