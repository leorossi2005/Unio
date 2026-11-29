//
//  DatePickerLogic.swift
//  UnioCore
//
//  Created by Leonardo Rossi on 12/12/25.
//  Copyright (C) 2026 Leonardo Rossi
//  SPDX-License-Identifier: GPL-3.0-or-later
//

import Foundation

public struct CalendarCell: Identifiable, Equatable, Sendable {
    public var id: Date { date }
    public let dayNumber: String
    public let isCurrentMonth: Bool
    public var hasActivity: Bool
    public var activityQuantity: Double
    public let date: Date
}

public struct FractionDay: Identifiable, Equatable, Hashable, Sendable {
    public var id: Date { date }
    public let dayNumber: String
    public let weekdayString: String
    public let isOutOfBounds: Bool
    public let date: Date
}

@MainActor
@Observable
public class DatePickerCache {
    public static let shared = DatePickerCache()
    
    private init() {}
    
    public var monthGrids: [String: [CalendarCell]] = [:]
    public var academicWeeks: [[FractionDay]] = []
    public var additionalWeek: [FractionDay] = []
    public var currentYear: String = ""
    
    private var activeDatesByDay: [SolarDay: Double] = [:]
    private var cachedLocaleIdentifier: String? = nil
    private var cachedFirstWeekday: Int? = nil
    private var cachedTimeZoneIdentifier: String? = nil

    private func invalidateIfCalendarChanged(
        localeIdentifier: String,
        firstWeekday: Int,
        timeZoneIdentifier: String
    ) {
        if cachedLocaleIdentifier != localeIdentifier ||
            cachedFirstWeekday != firstWeekday ||
            cachedTimeZoneIdentifier != timeZoneIdentifier {
            monthGrids = [:]
            academicWeeks = []
            additionalWeek = []
            currentYear = ""
            cachedLocaleIdentifier = localeIdentifier
            cachedFirstWeekday = firstWeekday
            cachedTimeZoneIdentifier = timeZoneIdentifier
        }
    }

    private func applyActivities(
        to cells: [CalendarCell],
        using datesByDay: [SolarDay: Double],
        calendar: Calendar
    ) -> [CalendarCell] {
        cells.map { cell in
            let cellDay = SolarDay(date: cell.date, in: calendar)
            if let quantity = datesByDay[cellDay] {
                return CalendarCell(
                    dayNumber: cell.dayNumber,
                    isCurrentMonth: cell.isCurrentMonth,
                    hasActivity: true,
                    activityQuantity: quantity,
                    date: cell.date
                )
            } else {
                return CalendarCell(
                    dayNumber: cell.dayNumber,
                    isCurrentMonth: cell.isCurrentMonth,
                    hasActivity: false,
                    activityQuantity: 0.0,
                    date: cell.date
                )
            }
        }
    }
    
    public func updateActivities(dates: [Date: Double]) {
        let calendar = Calendar.autoupdatingCurrent
        var byDay: [SolarDay: Double] = [:]
        byDay.reserveCapacity(dates.count)
        for (date, quantity) in dates {
            byDay[SolarDay(date: date, in: calendar)] = quantity
        }
        self.activeDatesByDay = byDay
        
        for monthKey in monthGrids.keys {
            guard let cells = monthGrids[monthKey] else { continue }
            monthGrids[monthKey] = applyActivities(to: cells, using: byDay, calendar: calendar)
        }
    }
    
    public func generateMonthGrid(for date: Date, monthName: String) async {
        let currentCalendar = Calendar.autoupdatingCurrent
        let localeIdentifier = currentCalendar.locale?.identifier ?? ""
        let firstWeekday = currentCalendar.firstWeekday
        let timeZoneIdentifier = currentCalendar.timeZone.identifier
        invalidateIfCalendarChanged(
            localeIdentifier: localeIdentifier,
            firstWeekday: firstWeekday,
            timeZoneIdentifier: timeZoneIdentifier
        )

        let cacheKey = "\(monthName)-\(date.yearSymbol)"
        guard monthGrids[cacheKey] == nil else { return }
        
        let snapshotActivities = activeDatesByDay
        let cells: [CalendarCell] = await Task.detached(priority: .userInitiated) { [snapshotActivities] in
            let calendar = Calendar.autoupdatingCurrent
            
            guard let monthInterval = calendar.dateInterval(of: .month, for: date) else { return [] }
            let startOfMonth = monthInterval.start
            
            let startWeekday = calendar.component(.weekday, from: startOfMonth)
            let startOffset = (startWeekday - calendar.firstWeekday + 7) % 7
            
            let startDate = calendar.date(byAdding: .day, value: -startOffset, to: startOfMonth) ?? startOfMonth
            
            return (0..<42).compactMap { offset -> CalendarCell? in
                guard let cellDate = calendar.date(byAdding: .day, value: offset, to: startDate) else { return nil }
                
                let cellDay = SolarDay(date: cellDate, in: calendar)
                let isCurrentMonth = calendar.isDate(cellDate, equalTo: startOfMonth, toGranularity: .month)
                let dayValue = calendar.component(.day, from: cellDate)
                let quantity = snapshotActivities[cellDay]
                
                return CalendarCell(
                    dayNumber: "\(dayValue)",
                    isCurrentMonth: isCurrentMonth,
                    hasActivity: quantity != nil,
                    activityQuantity: quantity ?? 0,
                    date: cellDate
                )
            }
        }.value
        
        guard cachedLocaleIdentifier == localeIdentifier,
              cachedFirstWeekday == firstWeekday,
              cachedTimeZoneIdentifier == timeZoneIdentifier else { return }
        let finalCells = activeDatesByDay == snapshotActivities
            ? cells
            : applyActivities(to: cells, using: activeDatesByDay, calendar: Calendar.autoupdatingCurrent)
        self.monthGrids[cacheKey] = finalCells
    }
    
    public func generateAcademicWeeks(selectedYear: String) async {
        let currentCalendar = Calendar.autoupdatingCurrent
        let localeIdentifier = currentCalendar.locale?.identifier ?? ""
        let firstWeekday = currentCalendar.firstWeekday
        let timeZoneIdentifier = currentCalendar.timeZone.identifier
        invalidateIfCalendarChanged(
            localeIdentifier: localeIdentifier,
            firstWeekday: firstWeekday,
            timeZoneIdentifier: timeZoneIdentifier
        )

        guard currentYear != selectedYear, let yearInt = Int(selectedYear) else { return }
        
        let (weeks, extraWeek): ([[FractionDay]], [FractionDay]) = await Task.detached(priority: .userInitiated) {
            let startAcademicYear = Date(year: yearInt, month: 10, day: 1)
            let endAcademicYear = Date(year: yearInt + 1, month: 9, day: 30)
            
            guard let initialWeekStart = startAcademicYear.startOfWeek() else { return ([], []) }
            
            var weekStarts = Array(sequence(first: initialWeekStart) { current in
                let next = current.add(type: .weekOfYear, value: 1)
                return next <= endAcademicYear ? next : nil
            })
            
            if let lastStart = weekStarts.last {
                weekStarts.append(lastStart.add(type: .weekOfYear, value: 1))
            }
            
            var allWeeks = weekStarts.map { weekStart -> [FractionDay] in
                weekStart.weekDates().map { date in
                    FractionDay(
                        dayNumber: "\(date.day)",
                        weekdayString: date.getCurrentWeekdaySymbol(length: .abbreviated),
                        isOutOfBounds: date.isOutOfAcademicBounds(for: yearInt),
                        date: date
                    )
                }
            }
            
            let extraWeek = allWeeks.popLast() ?? []
            return (allWeeks, extraWeek)
        }.value
        
        guard cachedLocaleIdentifier == localeIdentifier,
              cachedFirstWeekday == firstWeekday,
              cachedTimeZoneIdentifier == timeZoneIdentifier else { return }
        self.academicWeeks = weeks
        self.additionalWeek = extraWeek
        self.currentYear = selectedYear
    }
}

