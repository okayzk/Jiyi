// Modified by Targo contributors.
import AppKit

@main
struct TargoApp {
    @MainActor
    static func main() {
        // The text recognition helper is this executable too; it exits here.
        TextRecognizer.runIfHelper(CommandLine.arguments)
        let app = NSApplication.shared
        let delegate = AppDelegate()
        app.delegate = delegate
        app.run()
    }
}
