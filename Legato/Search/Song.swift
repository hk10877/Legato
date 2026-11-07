//
//  Song.swift
//  Legato
//

import Foundation

// One song from Apple's music catalog
struct Song {
    let id: Int
    let title: String
    let artist: String
    let albumID: Int
    let albumTitle: String
    let artworkURL: URL?
    let previewURL: URL?
    let trackNumber: Int
    let discNumber: Int
    let durationMs: Int

    // Song length as m:ss, for example 2:33
    var lengthText: String {
        let totalSeconds = durationMs / 1000
        return String(format: "%d:%02d", totalSeconds / 60, totalSeconds % 60)
    }
}
