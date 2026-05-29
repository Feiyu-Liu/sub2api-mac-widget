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
                Text("(\(accounts.count))")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Spacer()
                if isLoadingAccounts {
                    ProgressView().controlSize(.small)
                }
            }

            if accounts.isEmpty && !isLoadingAccounts {
                Text("No accounts loaded")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            } else {
                LazyVStack(spacing: 6) {
                    ForEach(accounts) { account in
                        NavigationLink {
                            AccountDetailView(account: account, todayStats: todayStats[String(account.id)])
                        } label: {
                            CompactAccountRow(account: account, stats: todayStats[String(account.id)])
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

    private func startAutoRefresh() {
        autoRefreshTask?.cancel()
        autoRefreshTask = Task {
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 30_000_000_000)
                if Task.isCancelled { break }
                await session.refreshNow()
                if session.isAdmin {
                    await loadAccounts()
                }
            }
        }
    }
}

private struct CompactAccountRow: View {
    let account: AccountListItem
    let stats: AccountTodayStats?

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
