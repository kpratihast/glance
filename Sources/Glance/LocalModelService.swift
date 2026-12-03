import Foundation
import GlanceCore

enum ModelConnectionError: Error, LocalizedError {
    case unavailable, modelMissing
    var errorDescription: String? {
        switch self {
        case .unavailable: return "The configured local server is unavailable. Start your server, then reconnect in Settings. Glance does not launch model servers."
        case .modelMissing: return "The server does not advertise the configured model. Use Discover models, or default_model for the model selected by MLX-LM."
        }
    }
}

/// Connects to a user-managed server. Never starts, downloads, or stops a model server.
@MainActor
final class LocalModelService {
    private let client = VLLMClient()

    func checkConnection(_ configuration: LocalServerConfiguration) async throws {
        _ = try configuration.validatedURL()
        // Many hosted providers do not expose /models. Validate with the explicit test or first request.
        if !configuration.isLoopback {
            guard !configuration.model.isEmpty, configuration.model != LocalServerConfiguration.serverDefaultModel else { throw LocalServerError.missingModel }
            return
        }
        do {
            let models = try await client.models(configuration: configuration)
            guard configuration.acceptsAdvertisedModels(models) else { throw ModelConnectionError.modelMissing }
        } catch {
            if Task.isCancelled { throw CancellationError() }
            if error is ModelConnectionError || error is LocalServerError || error is InferenceError { throw error }
            throw ModelConnectionError.unavailable
        }
    }
}
