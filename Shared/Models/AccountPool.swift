import Foundation

// MARK: - Account List

struct AccountListItem: Codable, Identifiable {
    let id: Int64
    let name: String
    let platform: String
    let type: String
    let status: String
    let concurrency: Int
    let priority: Int
    let rateMultiplier: Double
    let schedulable: Bool
    let errorMessage: String?
    let currentConcurrency: Int?
    let currentWindowCost: Double?
    let activeSessions: Int?
    let currentRPM: Int?
    let quotaLimit: Double?
    let quotaUsed: Double?
    let quotaDailyLimit: Double?
    let quotaDailyUsed: Double?
    let lastUsedAt: Date?

    enum CodingKeys: String, CodingKey {
        case id, name, platform, type, status, concurrency, priority, schedulable
        case rateMultiplier = "rate_multiplier"
        case errorMessage = "error_message"
        case currentConcurrency = "current_concurrency"
        case currentWindowCost = "current_window_cost"
        case activeSessions = "active_sessions"
        case currentRPM = "current_rpm"
        case quotaLimit = "quota_limit"
        case quotaUsed = "quota_used"
        case quotaDailyLimit = "quota_daily_limit"
        case quotaDailyUsed = "quota_daily_used"
        case lastUsedAt = "last_used_at"
    }
}

// MARK: - Paginated Response

struct PaginatedResponse<T: Codable>: Codable {
    let items: T
    let total: Int64
    let page: Int
    let pageSize: Int

    enum CodingKeys: String, CodingKey {
        case items, total, page
        case pageSize = "page_size"
    }
}

// MARK: - Batch Today Stats

struct BatchTodayStatsRequest: Codable {
    let accountIDs: [Int64]

    enum CodingKeys: String, CodingKey {
        case accountIDs = "account_ids"
    }
}

struct BatchTodayStatsResponse: Codable {
    let stats: [String: AccountTodayStats]
}

struct AccountTodayStats: Codable {
    let requests: Int64
    let tokens: Int64
    let cost: Double
    let standardCost: Double
    let userCost: Double

    enum CodingKeys: String, CodingKey {
        case requests, tokens, cost
        case standardCost = "standard_cost"
        case userCost = "user_cost"
    }
}

// MARK: - Account Usage (Real-time Quota)

struct AccountUsageInfo: Codable {
    let source: String?
    let updatedAt: Date?
    let fiveHour: AccountUsageProgress?
    let sevenDay: AccountUsageProgress?
    let error: String?

    enum CodingKeys: String, CodingKey {
        case source, error
        case updatedAt = "updated_at"
        case fiveHour = "five_hour"
        case sevenDay = "seven_day"
    }
}

struct AccountUsageProgress: Codable {
    let utilization: Double
    let resetsAt: Date?
    let remainingSeconds: Int?
    let windowStats: AccountWindowStats?
    let usedRequests: Int64?
    let limitRequests: Int64?

    enum CodingKeys: String, CodingKey {
        case utilization
        case resetsAt = "resets_at"
        case remainingSeconds = "remaining_seconds"
        case windowStats = "window_stats"
        case usedRequests = "used_requests"
        case limitRequests = "limit_requests"
    }
}

struct AccountWindowStats: Codable {
    let requests: Int64
    let tokens: Int64
    let cost: Double
    let standardCost: Double
    let userCost: Double

    enum CodingKeys: String, CodingKey {
        case requests, tokens, cost
        case standardCost = "standard_cost"
        case userCost = "user_cost"
    }
}
