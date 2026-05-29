import SwiftUI
import WidgetKit

struct HomeView: View {
    @EnvironmentObject var session: UserSession
    @State private var isRefreshing: Bool = false
    @State private var autoRefreshTask: Task<Void, Never>?

    // Account pool state (admin only)
    @State private var accounts: [AccountListItem] = []
    @State private var todayStats: [String: AccountTodayStats] = [:]
    @State private var isLoadingAccounts = false
    @State private var selectedPlatform: String?
    @State private var accountUsageInfo: [String: AccountUsageInfo] = [:]

    private let platforms = ["openai", "anthropic", "gemini", "antigravity", "bedrock"]

    private var filteredAccounts: [AccountListItem] {
        if let platform = selectedPlatform {
            return accounts.filter { $0.platform == platform }
        }
        return accounts
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                header
                Divider()
                if let stats = session.latestStats {
                    statsView(stats)
                } else {
                    ContentUnavailableView(
                        "No data yet",
                        systemImage: "icloud.slash",
                        description: Text("Tap refresh to fetch your latest usage")
                    )
                    .frame(maxHeight: .infinity)
                }
                Divider()
                footer
            }
        }
        .task {
            await session.refreshNow()
            if session.isAdmin {
                await loadAccounts()
                await loadAccountUsage()
            }
            startAutoRefresh()
        }
        .onDisappear {
            autoRefreshTask?.cancel()
        }
    }

    private var header: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text("Hello, \(session.email)")
                    .font(.headline)
                if let updated = session.lastUpdatedAt {
                    Text("Last updated: \(Formatting.relativeTime(updated))")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            Spacer()
            Button(action: manualRefresh) {
                if isRefreshing {
                    ProgressView().controlSize(.small)
                } else {
                    Label("Refresh", systemImage: "arrow.clockwise")
                }
            }
            .disabled(isRefreshing)
        }
        .padding()
    }

    private func statsView(_ stats: DashboardStats) -> some View {
        ScrollView {
            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
                StatCard(title: "Today Cost", value: Formatting.cost(stats.todayActualCost), accent: .orange)
                StatCard(title: "Today Tokens", value: Formatting.shortNumber(stats.todayTokens), accent: .blue)
                StatCard(title: "Today Requests", value: Formatting.longNumber(stats.todayRequests), accent: .green)
                StatCard(title: "Total Cost", value: Formatting.cost(stats.totalActualCost), accent: .purple)
                StatCard(title: "RPM / TPM", value: "\(stats.rpm) / \(Formatting.shortNumber(stats.tpm))", accent: .teal)
                StatCard(title: "Active Keys", value: "\(stats.activeAPIKeys) / \(stats.totalAPIKeys)", accent: .indigo)
            }
            .padding()

            if session.isAdmin {
                accountPoolSection
            }
        }
    }

    private var accountPoolSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Account Pool")
                    .font(.subheadline)
                    .fontWeight(.semibold)
                Text("(\(filteredAccounts.count))")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Spacer()
                if isLoadingAccounts {
                    ProgressView().controlSize(.small)
                }
            }

            // Platform filter
            Menu {
                Button("All Platforms") { selectedPlatform = nil }
                ForEach(platforms, id: \.self) { p in
                    Button(p.capitalized) { selectedPlatform = p }
                }
            } label: {
                HStack(spacing: 4) {
                    Text(selectedPlatform?.capitalized ?? "All Platforms")
                        .font(.caption)
                    Image(systemName: "chevron.down")
                        .font(.caption2)
                }
            }
            .buttonStyle(.bordered)

            if filteredAccounts.isEmpty && !isLoadingAccounts {
                Text("No accounts loaded")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            } else {
                LazyVStack(spacing: 6) {
                    ForEach(filteredAccounts) { account in
                        NavigationLink {
                            AccountDetailView(account: account, todayStats: todayStats[String(account.id)])
                        } label: {
                            CompactAccountRow(account: account, stats: todayStats[String(account.id)], usageInfo: accountUsageInfo[String(account.id)])
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
        .padding(.horizontal)
        .padding(.bottom)
    }

    private var footer: some View {
        HStack {
            if let err = session.errorMessage {
                Label(err, systemImage: "exclamationmark.triangle.fill")
                    .font(.caption)
                    .foregroundStyle(.red)
            } else {
                Text("Auto refresh every 30s when app is open")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Button(role: .destructive) {
                Task {
                    await AuthService.shared.logout()
                    session.markLoggedOut()
                    WidgetCenter.shared.reloadAllTimelines()
                }
            } label: {
                Text("Sign Out").font(.caption)
            }
            .buttonStyle(.borderless)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
    }

    private func manualRefresh() {
        isRefreshing = true
        Task {
            defer { isRefreshing = false }
            await session.refreshNow()
            if session.isAdmin {
                await loadAccounts()
                await loadAccountUsage()
            }
        }
    }

    private func loadAccounts() async {
        isLoadingAccounts = true
        do {
            let resp = try await AdminService.shared.fetchAccounts()
            accounts = resp.items
            let ids = resp.items.map(\.id)
            if !ids.isEmpty {
                todayStats = try await AdminService.shared.fetchBatchTodayStats(accountIDs: ids)
            }
        } catch {
            // Silently fail — account pool is supplementary info
        }
        isLoadingAccounts = false
    }

    private func loadAccountUsage() async {
        let ids = accounts.map(\.id)
        var results: [String: AccountUsageInfo] = [:]
        await withTaskGroup(of: (String, AccountUsageInfo?).self) { group in
            for id in ids {
                group.addTask {
                    let key = String(id)
                    if let usage = try? await AdminService.shared.fetchAccountUsage(accountID: id) {
                        return (key, usage)
                    }
                    return (key, nil)
                }
            }
            for await (key, usage) in group {
                if let usage { results[key] = usage }
            }
        }
        accountUsageInfo = results
    }

    private func startAutoRefresh() {
        autoRefreshTask?.cancel()
        autoRefreshTask = Task {
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 30_000_000_000)
                if Task.isCancelled { break }
                await session.refreshNow()
                if session.isAdmin {
                    await loadAccounts()
                    await loadAccountUsage()
                }
            }
        }
    }
}

private struct CompactAccountRow: View {
    let account: AccountListItem
    let stats: AccountTodayStats?
    let usageInfo: AccountUsageInfo?

    private var statusColor: Color {
        switch account.status {
        case "active": account.schedulable ? .green : .yellow
        case "error": .red
        default: .gray
        }
    }

    var body: some View {
        HStack(spacing: 8) {
            Circle()
                .fill(statusColor)
                .frame(width: 8, height: 8)

            Text(account.name)
                .lineLimit(1)
                .font(.body)

            Text(account.platform.capitalized)
                .font(.caption2)
                .padding(.horizontal, 5)
                .padding(.vertical, 2)
                .background(platformColor.opacity(0.15), in: Capsule())
                .foregroundStyle(platformColor)

            Spacer()

            if let five = usageInfo?.fiveHour {
                quotaProgressBar(five)
            }

            if let s = stats {
                Text(Formatting.shortNumber(s.tokens) + " tok")
                    .font(.caption)
                    .monospacedDigit()
                Text(Formatting.cost(s.cost))
                    .font(.caption)
                    .monospacedDigit()
            }

            if let cc = account.currentConcurrency {
                Text("\(cc)/\(account.concurrency)")
                    .font(.caption)
                    .monospacedDigit()
                    .foregroundStyle(cc >= account.concurrency ? .red : .secondary)
            }
        }
        .padding(.vertical, 5)
        .padding(.horizontal, 8)
        .background(.quaternary.opacity(0.3), in: RoundedRectangle(cornerRadius: 6))
    }

    @ViewBuilder
    private func quotaProgressBar(_ progress: AccountUsageProgress) -> some View {
        HStack(spacing: 3) {
            Text(String(format: "%.0f%%", progress.utilization))
                .font(.system(size: 9))
                .monospacedDigit()
                .foregroundStyle(progress.utilization > 90 ? .red : progress.utilization > 70 ? .orange : .secondary)
                .frame(width: 30, alignment: .trailing)
            ProgressView(value: min(progress.utilization / 100, 1.0))
                .tint(progress.utilization > 90 ? .red : progress.utilization > 70 ? .orange : .blue)
                .frame(width: 40)
        }
    }

    private var platformColor: Color {
        switch account.platform {
        case "openai": .green
        case "anthropic": .orange
        case "gemini": .blue
        case "antigravity": .purple
        case "bedrock": .teal
        default: .gray
        }
    }
}
