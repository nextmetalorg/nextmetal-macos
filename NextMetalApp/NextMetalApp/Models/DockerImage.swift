//
//  HubImage.swift
//  NextMetal
//

import Foundation

/// Plain value describing a Docker image.
struct DockerImage: Identifiable, Hashable {
    let id         : UUID
    let userId     : UUID?
    let name       : String
    let description: String
    let hubURL     : String
    let version    : String
    let tags       : [String]
    let status     : Int
    let createdAt  : Date?
}

