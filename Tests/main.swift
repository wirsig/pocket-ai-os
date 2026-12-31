// Läuft direkt auf dem Mac, ohne Simulator und ohne llama.cpp.
precondition(ReplyParser.safePath("../geheim") == nil)
precondition(ReplyParser.safePath("ordner/datei.txt") == "ordner/datei.txt")
print("Alle Tests bestanden")
precondition(ReplyParser.page("abcdef", "2", size: 4) == "Teil 2 von 2:\nef")
precondition(ReplyParser.page("abcdef", "ende", size: 4) == "Teil 2 von 2:\nef")
precondition(ReplyParser.page("abc", nil) == "abc")
