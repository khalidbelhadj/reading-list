import Foundation

/// The package's resource bundle: fonts and icon SVGs.
enum Resources {
    static func url(_ name: String, extension fileExtension: String, subdirectory: String) -> URL? {
        Bundle.module.url(
            forResource: name,
            withExtension: fileExtension,
            subdirectory: subdirectory
        )
    }
}
