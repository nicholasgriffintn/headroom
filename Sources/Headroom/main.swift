import Foundation

if CommandLine.arguments.contains("--scan") {
    ScanCommand.run()
} else {
    HeadroomApp.main()
}
