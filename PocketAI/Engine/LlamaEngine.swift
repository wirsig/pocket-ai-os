import Foundation
import LlamaSwift

struct Turn: Sendable {
    let isUser: Bool
    let text: String
}

enum EngineError: LocalizedError {
    case load, context, tooLong, decode
    var errorDescription: String? {
        switch self {
        case .load: "Modell konnte nicht geladen werden (Datei defekt oder zu wenig Speicher)."
        case .context: "Kontext konnte nicht erstellt werden (zu wenig Speicher?)."
        case .tooLong: "Die Nachricht ist für den Kontext zu lang."
        case .decode: "Fehler beim Berechnen der Antwort."
        }
    }
}

actor LlamaEngine {
    static let shared = LlamaEngine() // nur ein Modell im Speicher
    private var loadedPath: String?
    private var model: OpaquePointer?
    private var context: OpaquePointer?
    private let contextSize = 4096
    private let batchSize = 512
    private let maxNewTokens = 1024

    func load(path: String) throws {
        if path == loadedPath { return }
        unload()
        llama_backend_init()

        var modelParams = llama_model_default_params()
        modelParams.n_gpu_layers = 99
        guard let newModel = llama_model_load_from_file(path, modelParams) else { throw EngineError.load }

        var params = llama_context_default_params()
        params.n_ctx = UInt32(contextSize)
        params.n_batch = UInt32(batchSize)
        guard let newContext = llama_init_from_model(newModel, params) else {
            llama_model_free(newModel)
            throw EngineError.context
        }
        model = newModel
        context = newContext
        loadedPath = path
    }

    func unload() {
        if let context { llama_free(context) }
        if let model { llama_model_free(model) }
        context = nil
        model = nil
        loadedPath = nil
    }

    nonisolated func stream(_ turns: [Turn], system: String = "Du bist ein hilfreicher Assistent.", think: Bool = false) -> AsyncThrowingStream<String, Error> {
        AsyncThrowingStream { output in
            let task = Task {
                do {
                    try await self.generate(turns, system: system, think: think, into: output)
                    output.finish()
                } catch {
                    output.finish(throwing: error)
                }
            }
            output.onTermination = { _ in task.cancel() }
        }
    }

    // Bewusst ohne await: So kann während der Generierung nichts entladen werden.
    private func generate(_ turns: [Turn], system: String, think: Bool, into output: AsyncThrowingStream<String, Error>.Continuation) throws {
        guard let model, let context, let vocab = llama_model_get_vocab(model) else { throw EngineError.load }

        // Älteste Nachrichten weglassen, bis Prompt und Antwort in den Kontext passen.
        var history = turns
        let maxNewTokens = think ? 2048 : self.maxNewTokens
        var tokens = tokenize(prompt(history, system, think), vocab)
        while tokens.count > contextSize - maxNewTokens, history.count > 1 {
            history.remove(at: history.count > 2 ? 1 : 0)
            tokens = tokenize(prompt(history, system, think), vocab)
        }
        guard !tokens.isEmpty, tokens.count <= contextSize - maxNewTokens else { throw EngineError.tooLong }

        llama_memory_clear(llama_get_memory(context), true)

        let sampler = llama_sampler_chain_init(llama_sampler_chain_default_params())
        defer { llama_sampler_free(sampler) }
        llama_sampler_chain_add(sampler, llama_sampler_init_top_k(20))
        llama_sampler_chain_add(sampler, llama_sampler_init_top_p(0.8, 1))
        llama_sampler_chain_add(sampler, llama_sampler_init_temp(0.7))
        llama_sampler_chain_add(sampler, llama_sampler_init_dist(UInt32.random(in: 0..<UInt32.max)))

        for start in stride(from: 0, to: tokens.count, by: batchSize) {
            if Task.isCancelled { return }
            var chunk = Array(tokens[start..<min(start + batchSize, tokens.count)])
            try decode(&chunk, context)
        }

        var pending: [UInt8] = []
        for _ in 0..<maxNewTokens {
            if Task.isCancelled { return }
            let token = llama_sampler_sample(sampler, context, -1)
            if llama_vocab_is_eog(vocab, token) { break }

            var buffer = [CChar](repeating: 0, count: 256)
            let length = llama_token_to_piece(vocab, token, &buffer, 256, 0, false)
            if length > 0 { pending += buffer.prefix(Int(length)).map { UInt8(bitPattern: $0) } }
            // Umlaute und Emojis können auf mehrere Tokens verteilt sein.
            if let text = String(bytes: pending, encoding: .utf8) {
                output.yield(text)
                pending.removeAll()
            }
            var next = [token]
            try decode(&next, context)
        }
    }

    private func decode(_ tokens: inout [llama_token], _ context: OpaquePointer) throws {
        let status = tokens.withUnsafeMutableBufferPointer {
            llama_decode(context, llama_batch_get_one($0.baseAddress, Int32($0.count)))
        }
        if status != 0 { throw EngineError.decode }
    }

    private func tokenize(_ text: String, _ vocab: OpaquePointer) -> [llama_token] {
        let bytes = Int32(text.utf8.count)
        var tokens = [llama_token](repeating: 0, count: Int(bytes) + 16)
        let count = llama_tokenize(vocab, text, bytes, &tokens, Int32(tokens.count), true, true)
        return count > 0 ? Array(tokens.prefix(Int(count))) : []
    }

    // ChatML-Format (Qwen). Der leere think-Block schaltet bei Qwen3 das lange "Nachdenken" ab.
    private func prompt(_ turns: [Turn], _ system: String, _ think: Bool) -> String {
        var text = "<|im_start|>system\n\(system)<|im_end|>\n"
        for turn in turns {
            text += "<|im_start|>\(turn.isUser ? "user" : "assistant")\n\(turn.text)<|im_end|>\n"
        }
        return text + "<|im_start|>assistant\n<think>\n" + (think ? "" : "\n</think>\n\n")
    }
}
