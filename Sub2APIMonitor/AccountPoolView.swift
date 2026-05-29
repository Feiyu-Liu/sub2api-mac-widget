import SwiftUI

struct AccountPoolView: View {
    @EnvironmentObject var session: UserSession
    @State private var accounts: [AccountListItem] = []
    @State private var todayStats: [String: AccountTodayStats] = [:]
    @State private var isLoading = false
    @State private var errorMessage: String?
    @State private var searchText = ""
    @State private var selectedPlatform: String?

    private let platforms = ["openai", "anthropic", "gemini", "antigravity", "bedrock"]

    private var filteredAccounts: [AccountListItem] {
        var result = accounts
        if let platform = selectedPlatform {
            result = result.filter { $0.platform == platform }
        }
        if !searchText.isEmpty {
            result = result.filter { $0.name.localizedCaseInsensitiveContains(searchText) }
        }
        return result
    }

    var body: some View {
        VStack(spacing: 0) {
            header
            filterBar
            Divider()

            if isLoading && accounts.isEmpty {
                ProgressView("Loading accounts...")
                    .frame(maxHeight: .infinity)
            } else if filteredAccounts.isEmpty {
                ContentUnavailableView(
                    "No Accounts",
                    systemImage: "server.rack",
                    description: Text(accounts.isEmpty ? "No upstream accounts configured" : "No matches for your filter")
                )
                .frame(maxHeight: .infinity)
            } else {
                accountList
            }

            Divider()
            footer
        }
        .task {
            await loadData()
        }
    }

    private var header: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text("Account Pool")
                    .font(.headline)
                Text("\(accounts.count) accounts")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Button(action: { Task { await loadData() } }) {
                if isLoading {
                    ProgressView().controlSize(.small)
                } else {
                    Label("Refresh", systemImage: "arrow.clockwise")
                }
            }
            .disabled(isLoading)
        }
        .padding()
    }

    private var filterBar: some View {
        HStack {
            Menu {
                Button("All Platforms") { selectedPlatform = nil }
                ForEach(platforms, id: \.self) { p in
                    Button(p.capitalized) { selectedPlatform = p }
                }
            } label: {
                HStack(spacing: 4) {
                    Text(selectedPlatform?.capitalized ?? "All Platforms")
                    Image(systemName: "chevron.down")
                        .font(.caption2)
                }
            }
            .buttonStyle(.bordered)

            TextField("Search accounts...", text: $searchText)
                .textFieldStyle(.roundedBorder)
                .frame(maxWidth: 200)
        }
        .padding(.horizontal)
        .padding(.bottom, 8)
    }

    private var accountList: some View {
        List {
            ForEach(filteredAccounts) { account in
                NavigationLink {
                    AccountDetailView(account: account, todayStats: todayStats[String(account.id)])
                } label: {
                    AccountRow(account: account, stats: todayStats[String(account.id)])
                }
            }
        }
        .listStyle(.inset)
    }

    private var footer: some View {
        HStack {
            if let err = errorMessage {
                Label(err, systemImage: "exclamationmark.triangle.fill")
                    .font(.caption)
                    .foregroundStyle(.red)
            }
            Spacer()
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
    }

    private func loadData() async {
        isLoading = true
        errorMessage = nil
        do {
            let resp = try await AdminService.shared.fetchAccounts()
            accounts = resp.items
            let ids = resp.items.map(\.id)
            if !ids.isEmpty {
                todayStats = try await AdminService.shared.fetchBatchTodayStats(accountIDs: ids)
            }
        } catch {
            errorMessage = error.localizedDescription
        }
        isLoading = false
    }
}

private struct AccountRow: View {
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
        HStack(spacing: 12) {
            Circle()
                .fill(statusColor)
                .frame(width: 10, height: 10)

            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    Text(account.name)
                        .font(.body)
                        .lineLimit(1)
                    platformBadge
                }
                HStack(spacing: 8) {
                    if let s = stats {
                        Label(Formatting.shortNumber(s.tokens) + " tok", systemImage: "number")
                        Label(Formatting.cost(s.cost), systemImage: "dollarsign")
                        Label(Formatting.longNumber(s.requests) + " req", systemImage: "arrowtriangle.right")
                    } else {
                        Text("No stats")
                            .foregroundStyle(.secondary)
                    }
                }
                .font(.caption)
                .foregroundStyle(.secondary)
            }

            Spacer()

            VStack(alignment: .trailing, spacing: 4) {
                if let cc = account.currentConcurrency {
                    Text("\(cc)/\(account.concurrency)")
                        .font(.caption)
                        .monospacedDigit()
                        .foregroundStyle(cc >= account.concurrency ? .red : .secondary)
                }
                if let quota = account.quotaLimit, quota > 0 {
                    let used = account.quotaUsed ?? 0
                    let pct = min(used / quota, 1.0)
                    VStack(alignment: .trailing, spacing: 2) {
                        Text("Quota \(Formatting.cost(used))/\(Formatting.cost(quota))")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                        ProgressView(value: pct)
                            .frame(width: 80)
                            .tint(pct > 0.9 ? .red : pct > 0.7 ? .orange : .blue)
                    }
                }
            }
        }
        .padding(.vertical, 4)
    }

    private var platformBadge: some View {
        Text(account.platform.capitalized)
            .font(.caption2)
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(platformColor.opacity(0.15), in: Capsule())
            .foregroundStyle(platformColor)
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
