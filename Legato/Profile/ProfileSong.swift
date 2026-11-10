//
//  ProfileSong.swift
//  Legato
//

import Foundation

// One song row on the Profile (Recently Viewed or My Ratings)
struct ProfileSong {
    let songID: Int
    let albumID: Int
    let title: String
    let artist: String
    // 1 to 10 half stars, only for My Ratings rows
    let ratingValue: Int?
}
