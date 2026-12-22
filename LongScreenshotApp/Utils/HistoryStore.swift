import UIKit

/// 一条历史长图记录
struct HistoryRecord: Codable, Identifiable, Hashable {
    let id: String
    let createdAt: Date
    let width: Int
    let height: Int
    let imageFileName: String
    let sourceName: String?
}

/// 历史长图本地存取：图片存沙盒 Documents/History，元数据存 records.json
enum HistoryStore {

    private static let directoryName = "History"
    private static let recordsFileName = "records.json"

    private static var historyDir: URL {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        return docs.appendingPathComponent(directoryName)
    }

    private static var recordsFile: URL {
        historyDir.appendingPathComponent(recordsFileName)
    }

    /// 读取全部记录，按时间倒序
    static func loadRecords() -> [HistoryRecord] {
        guard let data = try? Data(contentsOf: recordsFile),
              let records = try? JSONDecoder().decode([HistoryRecord].self, from: data) else {
            return []
        }
        return records.sorted { $0.createdAt > $1.createdAt }
    }

    /// 保存一张长图并写入记录，返回新记录
    @discardableResult
    static func add(image: UIImage, sourceName: String?) -> HistoryRecord {
        let id = UUID().uuidString
        let fileName = "\(id).png"
        let dir = historyDir
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)

        if let data = image.pngData() {
            try? data.write(to: dir.appendingPathComponent(fileName))
        }

        let record = HistoryRecord(
            id: id,
            createdAt: Date(),
            width: Int(image.size.width * image.scale),
            height: Int(image.size.height * image.scale),
            imageFileName: fileName,
            sourceName: sourceName
        )

        var records = loadRecords()
        records.insert(record, at: 0)
        save(records)
        return record
    }

    /// 按记录读取图片，文件缺失时返回 nil
    static func image(for record: HistoryRecord) -> UIImage? {
        let url = historyDir.appendingPathComponent(record.imageFileName)
        guard let data = try? Data(contentsOf: url) else { return nil }
        return UIImage(data: data)
    }

    /// 删除指定记录及其图片
    static func remove(id: String) {
        guard let record = loadRecords().first(where: { $0.id == id }) else { return }
        let records = loadRecords().filter { $0.id != id }
        save(records)
        try? FileManager.default.removeItem(at: historyDir.appendingPathComponent(record.imageFileName))
    }

    private static func save(_ records: [HistoryRecord]) {
        let dir = historyDir
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        if let data = try? JSONEncoder().encode(records) {
            try? data.write(to: recordsFile)
        }
    }
}
