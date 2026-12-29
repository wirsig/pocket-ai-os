import Foundation
import llama

/// A small integration check for the llama.cpp framework.
/// This confirms that the package is linked and its C API is callable.
/// It does not load a GGUF model yet.
enum LlamaEngineStatus {
    static func frameworkCheck() -> String {
        let params = llama_context_default_params()
        return "llama.cpp linked • default context: \(params.n_ctx) tokens"
    }
}
