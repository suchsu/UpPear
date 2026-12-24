import Foundation

protocol HTTPClient: Sendable {
    func fetch(_ request: URLRequest) async throws -> Data
}

struct HTTPPayload: Sendable {
    let data: Data
    let status: Int
    let headers: [String: String]
}

protocol HTTPResponseClient: HTTPClient {
    func response(_ request: URLRequest) async throws -> HTTPPayload
}

struct NetworkClient: HTTPResponseClient {
    private let maxBytes: Int
    private let session: URLSession

    init(maxBytes: Int = 10_000_000, session: URLSession = .shared) {
        self.maxBytes = maxBytes
        self.session = session
    }

    func fetch(_ request: URLRequest) async throws -> Data {
        let payload = try await response(request)
        guard (200..<300).contains(payload.status) else { throw CheckError.httpStatus(payload.status) }
        return payload.data
    }

    func response(_ request: URLRequest) async throws -> HTTPPayload {
        let (data, response) = try await session.data(for: request)
        guard let response = response as? HTTPURLResponse, data.count <= maxBytes else {
            throw CheckError.invalidResponse
        }
        var headers: [String: String] = [:]
        for (key, value) in response.allHeaderFields { headers[String(describing: key).lowercased()] = String(describing: value) }
        return HTTPPayload(data: data, status: response.statusCode, headers: headers)
    }
}

enum CheckError: Error, LocalizedError {
    case invalidResponse, noMetadata, httpStatus(Int), timedOut
    var errorDescription: String? {
        switch self {
        case .invalidResponse: L10n.text("Networking.92aa8c12", "更新源返回了无法读取的数据。")
        case .noMetadata: L10n.text("Networking.19b70363", "更新源没有可比较的版本信息。")
        case .httpStatus(let code): L10n.text("Networking.206ca86e", "更新源返回 HTTP %1$@。", code)
        case .timedOut: L10n.text("Networking.742494e8", "检查超时，请稍后重试。")
        }
    }
}

/// Bound network concurrency without launching every application at once.
func checkInBatches<Input: Sendable, Output: Sendable>(
    _ inputs: [Input], size: Int = 4,
    operation: @escaping @Sendable (Input) async -> Output
) async -> [Output] {
    var results: [Output] = []
    for start in stride(from: 0, to: inputs.count, by: size) {
        if Task.isCancelled { break }
        let batch = Array(inputs[start..<min(start + size, inputs.count)])
        let batchResults = await withTaskGroup(of: Output.self) { group in
            for input in batch { group.addTask { await operation(input) } }
            var values: [Output] = []
            for await value in group { values.append(value) }
            return values
        }
        results.append(contentsOf: batchResults)
    }
    return results
}
