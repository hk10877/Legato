//
//  ITunesItem.swift
//  Legato
//

import Foundation

// One result exactly as Apple sends it; every field is optional because albums and songs use different ones
struct ITunesItem: Decodable {
    let wrapperType: String?
    let collectionId: Int?
    let trackId: Int?
    let collectionName: String?
    let trackName: String?
    let artistName: String?
    let artworkUrl100: String?
    let releaseDate: String?
    let previewUrl: String?
    let trackNumber: Int?
    let discNumber: Int?
    let trackTimeMillis: Int?
}
