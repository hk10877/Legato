//
//  StarRatingView.swift
//  Legato
//

import UIKit

class StarRatingView: UIView {

    // gets star value
    var value: Int = 0 {
        didSet {
            updateStars()
        }
    }

    // called when user's finger lifts
    var onFinish: ((Int?) -> Void)?

    // turn on for lists, where the stars only display a rating
    var isReadOnly = false

    // turn off when a save is running
    var isEnabled = true {
        didSet {
            alpha = isEnabled ? 1 : 0.5
        }
    }

    private var starViews: [UIImageView] = []
    private var valueBeforeTouch = 0
    private var isSliding = false
    private let haptic = UISelectionFeedbackGenerator()

    override init(frame: CGRect) {
        super.init(frame: frame)
        setUp()
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        setUp()
    }

    // builds five star images + sets up voiceover
    private func setUp() {
        let stack = UIStackView()
        stack.axis = .horizontal
        stack.distribution = .fillEqually
        stack.spacing = 0
        stack.isUserInteractionEnabled = false
        stack.translatesAutoresizingMaskIntoConstraints = false
        addSubview(stack)
        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: trailingAnchor),
            stack.topAnchor.constraint(equalTo: topAnchor),
            stack.bottomAnchor.constraint(equalTo: bottomAnchor)
        ])
        for _ in 0..<5 {
            let imageView = UIImageView()
            imageView.contentMode = .scaleAspectFit
            stack.addArrangedSubview(imageView)
            starViews.append(imageView)
        }
        updateStars()
    }

    // draws each star as half, full, or empty
    private func updateStars() {
        let color: UIColor = value > 0 ? (UIColor(named: "LegatoBlue") ?? .systemBlue) : .systemGray3
        for (index, imageView) in starViews.enumerated() {
            let halfStepsBeforeStar = index * 2
            let symbol: String
            if value >= halfStepsBeforeStar + 2 {
                symbol = "star.fill"
            } else if value == halfStepsBeforeStar + 1 {
                symbol = "star.leadinghalf.filled"
            } else {
                symbol = "star"
            }
            imageView.image = UIImage(systemName: symbol)
            imageView.tintColor = color
        }
    }

    // turns finger's position into a value from 0 to 10
    private func update(from touch: UITouch) {
        let x = touch.location(in: self).x
        let fraction = min(max(x / bounds.width, 0), 1)
        let newValue = Int((fraction * 10).rounded(.up))
        if newValue != value {
            value = newValue
            haptic.selectionChanged()
        }
    }

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard !isReadOnly, isEnabled, let touch = touches.first else {
            return
        }
        valueBeforeTouch = value
        isSliding = true
        haptic.prepare()
        update(from: touch)
    }

    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard isSliding, let touch = touches.first else {
            return
        }
        update(from: touch)
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard isSliding else {
            return
        }
        isSliding = false
        // nothing to save if value of rating didn't change
        if value != valueBeforeTouch {
            onFinish?(value == 0 ? nil : value)
        }
    }
}
