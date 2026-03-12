import Foundation

/// Stores provider adapters configured for a router instance.
public final class ProviderRegistry {
    private let adaptersByKind: [AIProviderKind: any AIProviderAdapter]

    public init(configurations: [AIProviderConfiguration]) {
        var adapters: [AIProviderKind: any AIProviderAdapter] = [:]

        for configuration in configurations {
            let adapter: any AIProviderAdapter

            switch configuration.provider {
            case .openAI:
                adapter = OpenAIProviderAdapter(configuration: configuration)
            case .anthropic:
                adapter = AnthropicProviderAdapter(configuration: configuration)
            case .google:
                adapter = GoogleAIProviderAdapter(configuration: configuration)
            case .custom:
                adapter = CustomProviderAdapter(configuration: configuration)
            }

            adapters[configuration.provider] = adapter
        }

        self.adaptersByKind = adapters
    }

    public init(adapters: [any AIProviderAdapter]) {
        var adapterMap: [AIProviderKind: any AIProviderAdapter] = [:]

        for adapter in adapters {
            adapterMap[adapter.kind] = adapter
        }

        self.adaptersByKind = adapterMap
    }

    public func adapter(for provider: AIProviderKind) -> (any AIProviderAdapter)? {
        adaptersByKind[provider]
    }

    public var allAdapters: [any AIProviderAdapter] {
        Array(adaptersByKind.values)
    }
}
