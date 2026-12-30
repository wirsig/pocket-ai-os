// Läuft direkt auf dem Mac, ohne Simulator und ohne llama.cpp.
precondition(ReplyParser.split("a</think>b", think: true).answer == "b")
precondition(ReplyParser.split("unfertig", think: true).answer == "")
precondition(ReplyParser.split("direkt", think: false).answer == "direkt")
precondition(ReplyParser.safePath("../geheim") == nil)
precondition(ReplyParser.safePath("ordner/datei.txt") == "ordner/datei.txt")
print("Alle Tests bestanden")
