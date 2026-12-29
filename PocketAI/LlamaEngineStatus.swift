
import Foundation
import LlamaSwift

enum LlamaEngineStatus {
    static func frameworkCheck() -> String {
        llama_backend_init()
        return "llama.cpp erfolgreich eingebunden"
    }
}
