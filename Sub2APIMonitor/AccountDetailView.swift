import SwiftUI

struct AccountDetailView: View {
    let account: AccountListItem
    let todayStats: AccountTodayStats?

    @State private var usageInfo: AccountUsageInfo?
    @State private var isLoadingUsage = false
    @State private var usageError: String?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                accountHeader

                if let stats = todayStats {
                    todaySection(stats)
                }

                if usageInfo != nil || isLoadingUsage {
                    quotaSection
                }

                infoSection
            }
            .padding()
        }
        .task {
            await loadUsage()
        }
    }

    private var accountHeader: some View {
        HStack {
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 8) {
                    Text(account.name)
                        .font(.title2)
                        .fontWeight(.bold)
                    statusBadge
                }
                HStack(spacing: 8) {
                    platformBadge
                    Text(account.type)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            Spacer()
        }
    }

    private var statusBadge: some View {
        HStack(spacing: 4) {
            Circle()
                .fill(statusColor)
                .frame(width: 8, height: 8)
            Text(account.status.capitalized)
                .font(.caption)
                .fontWeight(.medium)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 3)
        .background(statusColor.opacity(0.12), in: Capsule())
        .foregroundStyle(statusColor)
    }

    private var statusColor: Color {
        switch account.status {
        case "active": account.schedulable ? .green : .yellow
        case "error": .red
        default: .gray
        }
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

    private func todaySection(_ stats: AccountTodayStats) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Today")
                .font(.subheadline)
                .fontWeight(.semibold)
            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                StatCard(title: "Cost", value: Formatting.cost(stats.cost), accent: .orange)
                StatCard(title: "Standard Cost", value: Formatting.cost(stats.standardCost), accent: .yellow)
                StatCard(title: "Tokens", value: Formatting.shortNumber(stats.tokens), accent: .blue)
                StatCard(title: "Requests", value: Formatting.longNumber(stats.requests), accent: .green)
            }
        }
    }

    private var quotaSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Real-time Quota")
                .font(.subheadline)
                .fontWeight(.semibold)

            if isLoadingUsage {
                ProgressView()
                    .frame(maxWidth: .infinity)
            }

            if let err = usageError {
                Label(err, systemImage: "exclamationmark.triangle.fill")
                    .font(.caption)
                    .foregroundStyle(.red)
            }

            if let usage = usageInfo {
                if let five = usage.fiveHour {
                    quotaBar(title: "5h Window", progress: five)
                }
                if let seven = usage.sevenDay {
                    quotaBar(title: "7d Window", progress: seven)
                }
                if usage.fiveHour == nil && usage.sevenDay == nil {
                    Text("No quota data available for this account type")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .padding(12)
        .background(.quaternary.opacity(0.3), in: RoundedRectangle(cornerRadius: 10))
    }

    private func quotaBar(title: String, progress: AccountUsageProgress) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(title)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Spacer()
                Text(String(format: "%.1f%%", progress.utilization))
                    .font(.caption)
                    .monospacedDigit()
                    .foregroundStyle(progress.utilization > 90 ? .red : progress.utilization > 70 ? .orange : .primary)
            }
            ProgressView(value: min(progress.utilization / 100, 1.0))
                .tint(progress.utilization > 90 ? .red : progress.utilization > 70 ? .orange : .blue)
            if let resets = progress.resetsAt {
                Text("Resets \(Formatting.relativeTime(resets))")
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
            }
            if let ws = progress.windowStats {
                HStack(spacing: 8) {
                    Text("\(Formatting.shortNumber(ws.tokens)) tok")
                    Text(Formatting.cost(ws.cost))
                }
                .font(.caption2)
                .foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 4)
    }

    private var infoSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Account Info")
                .font(.subheadline)
                .fontWeight(.semibold)

            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 8) {
                infoItem("Concurrency", value: {
                    if let cc = account.currentConcurrency {
                        "\(cc) / \(account.concurrency)"
                    } else {
                        "\(account.concurrency)"
                    }
                }())
                infoItem("Priority", value: "\(account.priority)")
                infoItem("Rate Multiplier", value: "\(account.rateMultiplier)")
                infoItem("Schedulable", value: account.schedulable ? "Yes" : "No")
            }

            if let msg = account.errorMessage, !msg.isEmpty {
                infoItem("Error", value: msg)
                    .foregroundStyle(.red)
            }
            if let last = account.lastUsedAt {
                infoItem("Last Used", value: Formatting.relativeTime(last))
            }
        }
        .padding(12)
        .background(.quaternary.opacity(0.3), in: RoundedRectangle(cornerRadius: 10))
    }

    private func infoItem(_ label: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label)
                .font(.caption2)
                .foregroundStyle(.secondary)
            Text(value)
                .font(.caption)
                .lineLimit(2)
        }
    }

    private func loadUsage() async {
        isLoadingUsage = true
        usageError = nil
        do {
            usageInfo = try await AdminService.shared.fetchAccountUsage(accountID: account.id)
        } catch {
            usageError = error.localizedDescription
        }
        isLoadingUsage = false
    }
}
