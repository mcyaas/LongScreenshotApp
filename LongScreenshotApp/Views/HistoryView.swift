import SwiftUI

/// 历史长图列表页
struct HistoryView: View {
    @State private var records: [HistoryRecord] = HistoryStore.loadRecords()
    @State private var selected: HistoryRecord?
    @State private var showSelected = false

    var body: some View {
        List {
            if records.isEmpty {
                emptyState
            } else {
                ForEach(records) { record in
                    Button {
                        selected = record
                        showSelected = true
                    } label: {
                        HistoryRow(record: record)
                    }
                    .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                        Button(role: .destructive) {
                            remove(record)
                        } label: {
                            Label("删除", systemImage: "trash")
                        }
                    }
                }
            }
        }
        .navigationTitle("历史长图")
        .navigationDestination(isPresented: $showSelected) {
            if let record = selected, let image = HistoryStore.image(for: record) {
                ResultView(image: image, onBack: { showSelected = false })
            } else {
                Text("图片已缺失")
                    .foregroundColor(.secondary)
            }
        }
    }

    private var emptyState: some View {
        VStack(spacing: 16) {
            Spacer(minLength: 80)
            Image(systemName: "photo.stack")
                .font(.system(size: 48))
                .foregroundColor(.secondary)
            Text("暂无历史长图")
                .font(.headline)
            Text("拼接完成的长图会保存在这里")
                .font(.subheadline)
                .foregroundColor(.secondary)
            Spacer(minLength: 80)
        }
        .frame(maxWidth: .infinity)
        .listRowSeparator(.hidden)
    }

    private func remove(_ record: HistoryRecord) {
        HistoryStore.remove(id: record.id)
        records = HistoryStore.loadRecords()
    }
}

/// 历史记录行
private struct HistoryRow: View {
    let record: HistoryRecord

    private var dateText: String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_CN")
        formatter.dateFormat = "yyyy-MM-dd HH:mm"
        return formatter.string(from: record.createdAt)
    }

    var body: some View {
        HStack(spacing: 12) {
            Group {
                if let image = HistoryStore.image(for: record) {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFit()
                } else {
                    Color.secondary.opacity(0.1)
                }
            }
            .frame(width: 64, height: 84)
            .background(Color(.secondarySystemBackground))
            .clipShape(RoundedRectangle(cornerRadius: 8))

            VStack(alignment: .leading, spacing: 6) {
                Text(dateText)
                    .font(.subheadline)
                    .fontWeight(.semibold)
                Text("\(record.width) × \(record.height) px")
                    .font(.caption)
                    .foregroundColor(.secondary)
                if let name = record.sourceName, !name.isEmpty {
                    Text(name)
                        .font(.caption2)
                        .foregroundColor(.secondary)
                }
            }

            Spacer()

            Image(systemName: "chevron.right")
                .font(.caption)
                .foregroundColor(.secondary)
        }
        .padding(.vertical, 6)
    }
}
