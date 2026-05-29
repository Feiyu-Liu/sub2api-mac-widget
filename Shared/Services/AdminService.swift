import Foundation

actor AdminService {
    static let shared = AdminService()

    private let client = APIClient.shared

    func fetchAccounts(page: Int = 1, pageSize: Int = 100) async throws -> PaginatedResponse<[AccountListItem]> {
        let token = try await AuthService.shared.validAccessToken()
        do {
            return try await client.get(
                path: "/api/v1/admin/accounts",
                queryItems: [
                    URLQueryItem(name: "page", value: String(page)),
                    URLQueryItem(name: "page_size", value: String(pageSize)),
                    URLQueryItem(name: "lite", value: "true"),
                ],
                token: token,
                responseType: PaginatedResponse<[AccountListItem]>.self
            )
        } catch APIError.unauthorized {
            let newToken = try await AuthService.shared.refreshAccessToken()
            return try await client.get(
                path: "/api/v1/admin/accounts",
                queryItems: [
                    URLQueryItem(name: "page", value: String(page)),
                    URLQueryItem(name: "page_size", value: String(pageSize)),
                    URLQueryItem(name: "lite", value: "true"),
                ],
                token: newToken,
                responseType: PaginatedResponse<[AccountListItem]>.self
            )
        }
    }

    func fetchBatchTodayStats(accountIDs: [Int64]) async throws -> [String: AccountTodayStats] {
        let token = try await AuthService.shared.validAccessToken()
        let body = BatchTodayStatsRequest(accountIDs: accountIDs)
        do {
            let resp = try await client.post(
                path: "/api/v1/admin/accounts/today-stats/batch",
                body: body,
                token: token,
                responseType: BatchTodayStatsResponse.self
            )
            return resp.stats
        } catch APIError.unauthorized {
            let newToken = try await AuthService.shared.refreshAccessToken()
            let resp = try await client.post(
                path: "/api/v1/admin/accounts/today-stats/batch",
                body: body,
                token: newToken,
                responseType: BatchTodayStatsResponse.self
            )
            return resp.stats
        }
    }

    func fetchAccountUsage(accountID: Int64) async throws -> AccountUsageInfo {
        let token = try await AuthService.shared.validAccessToken()
        do {
            return try await client.get(
                path: "/api/v1/admin/accounts/\(accountID)/usage",
                token: token,
                responseType: AccountUsageInfo.self
            )
        } catch APIError.unauthorized {
            let newToken = try await AuthService.shared.refreshAccessToken()
            return try await client.get(
                path: "/api/v1/admin/accounts/\(accountID)/usage",
                token: newToken,
                responseType: AccountUsageInfo.self
            )
        }
    }
}
