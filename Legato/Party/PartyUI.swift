//
//  PartyUI.swift
//  Legato
//
//  Created by Kumari, Harshita on 11/6/26.
//

import UIKit

// Colors and time formats used by the party screens
enum PartyStyle {
    static let blue = UIColor(named: "LegatoBlue") ?? .systemBlue
    static let onBlue = UIColor(named: "LegatoOnBlue") ?? .white
    static let cream = UIColor(named: "LegatoCream") ?? .systemBackground
    static let surface = UIColor(named: "LegatoSurface") ?? .secondarySystemBackground
    static let ink = UIColor(named: "LegatoInk") ?? .label
    static let muted = UIColor(named: "LegatoMuted") ?? .secondaryLabel
    static let yellow = UIColor(named: "LegatoYellow") ?? .systemYellow

    // Turns milliseconds into a time like 0:30
    static func timeString(ms: Int) -> String {
        let total = max(0, ms / 1000)
        return String(format: "%d:%02d", total / 60, total % 60)
    }

    // Turns seconds into a countdown like 2h 5m
    static func countdownString(seconds: TimeInterval) -> String {
        let s = Int(seconds.rounded(.up))
        if s >= 86_400 { return "\(s / 86_400)d \((s % 86_400) / 3600)h" }
        if s >= 3600 { return "\(s / 3600)h \((s % 3600) / 60)m" }
        return String(format: "%d:%02d", s / 60, s % 60)
    }
}

// Downloads album covers and keeps them so they load faster next time
final class ImageLoader {
    static let shared = ImageLoader()
    private let cache = NSCache<NSURL, UIImage>()

    // Gets a cover from memory, or downloads it
    func image(for url: URL) async -> UIImage? {
        if let cached = cache.object(forKey: url as NSURL) { return cached }
        guard let result = try? await URLSession.shared.data(from: url),
              let image = UIImage(data: result.0) else { return nil }
        cache.setObject(image, forKey: url as NSURL)
        return image
    }
}

// Alert used by the party screens
extension UIViewController {
    // Shows a simple alert with an OK button
    func showPartyAlert(title: String, message: String? = nil, onOK: (() -> Void)? = nil) {
        let alert = UIAlertController(title: title, message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "OK", style: .default) { _ in onOK?() })
        present(alert, animated: true)
    }
}

