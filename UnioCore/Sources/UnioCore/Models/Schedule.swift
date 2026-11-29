//
//  Schedule.swift
//  UnioCore
//
//  Created by Leonardo Rossi on 16/06/2026.
//  Copyright (C) 2026 Leonardo Rossi
//  SPDX-License-Identifier: GPL-3.0-or-later
//

import Foundation

public struct Coordinates: Codable, Equatable, Sendable, Hashable {
    public let latitude: Double
    public let longitude: Double
    
    public init(latitude: Double, longitude: Double) {
        self.latitude = latitude
        self.longitude = longitude
    }
}

public struct LocationInfo: Codable, Equatable, Sendable {
    public let classroom: String
    // periphery:ignore
    public let building: String?
    public let address: String?
    public let capacity: Int?
    public let coordinates: Coordinates?
    public let status: LocationStatus
    
    public enum LocationStatus: String, Codable, Sendable {
        case physical, online, unassigned
        
        public init(from decoder: Decoder) throws {
            let container = try decoder.singleValueContainer()
            let rawValue = try container.decode(String.self)
            
            self = LocationStatus(rawValue: rawValue) ?? .physical
        }
    }
}

public struct Lesson: Codable, Equatable, Sendable, Identifiable {
    public let id: String
    public let code: String?
    public let type: EventType
    public let name: String?
    public let cleanName: String?
    public let tags: [String]
    public let group: TargetGroup
    public let startTime: Date
    public let endTime: Date
    public let durationMinutes: Int
    public let isCanceled: Bool
    public let color: String
    public let teachers: [String]
    public let location: LocationInfo?
    
    public enum TargetGroup: String, Codable, Sendable {
        case even, odd, all
    }
    
    public enum EventType: String, Codable, Sendable {
        case lesson, closure, pause, unknown
        
        public init(from decoder: Decoder) throws {
            let container = try decoder.singleValueContainer()
            let rawValue = try container.decode(String.self)
            
            self = EventType(rawValue: rawValue) ?? .unknown
        }
    }
}

public struct SolarDay: Hashable, Equatable, Sendable {
    public let year: Int
    public let month: Int
    public let day: Int

    public init(year: Int, month: Int, day: Int) {
        self.year = year
        self.month = month
        self.day = day
    }

    public init(date: Date, in calendar: Calendar) {
        let comps = calendar.dateComponents([.year, .month, .day], from: date)
        self.year = comps.year ?? 0
        self.month = comps.month ?? 0
        self.day = comps.day ?? 0
    }
}

public struct DailySchedule: Codable, Equatable, Sendable, Identifiable {
    public var id: Date { date }
    public let date: Date
    public let events: [Lesson]

    public static let romeCalendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Europe/Rome") ?? .current
        return calendar
    }()

    public var solarDay: SolarDay {
        SolarDay(date: date, in: Self.romeCalendar)
    }

    public func localStartOfDay(in calendar: Calendar = .autoupdatingCurrent) -> Date {
        let comps = Self.romeCalendar.dateComponents([.year, .month, .day], from: date)
        return calendar.date(from: DateComponents(year: comps.year, month: comps.month, day: comps.day)) ?? date
    }
}
