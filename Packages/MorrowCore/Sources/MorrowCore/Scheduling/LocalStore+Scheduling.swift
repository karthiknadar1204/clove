import Foundation

public extension LocalStore {
    func saveSchedulingPayload(_ data: Data) throws {
        guard data.count <= 250_000, let value = String(data: data, encoding: .utf8) else { throw SchedulingError.storage }
        try database.execute("INSERT INTO drafts(id,payload,updated_at) VALUES('scheduling-v1',?,?) ON CONFLICT(id) DO UPDATE SET payload=excluded.payload,updated_at=excluded.updated_at", [.text(value), .number(Date().timeIntervalSince1970)])
    }
    func schedulingPayload() throws -> Data? {
        try database.query("SELECT payload FROM drafts WHERE id='scheduling-v1'").first?["payload"]?.string.map { Data($0.utf8) }
    }
    func saveAppleSchedulingOperation(id: String, payload: Data) throws {
        guard UUID(uuidString: id) != nil, payload.count <= 250_000, let value = String(data: payload, encoding: .utf8) else { throw SchedulingError.storage }
        try database.execute("INSERT INTO drafts(id,payload,updated_at) VALUES(?,?,?) ON CONFLICT(id) DO UPDATE SET payload=excluded.payload,updated_at=excluded.updated_at", [.text("apple-scheduling/" + id), .text(value), .number(Date().timeIntervalSince1970)])
    }
    func appleSchedulingOperations() throws -> [Data] {
        try database.query("SELECT payload FROM drafts WHERE id LIKE 'apple-scheduling/%' ORDER BY updated_at DESC").compactMap { $0["payload"]?.string.map { Data($0.utf8) } }
    }
}
