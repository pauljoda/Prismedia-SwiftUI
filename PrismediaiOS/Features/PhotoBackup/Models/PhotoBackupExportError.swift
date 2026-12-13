import Foundation

/// An item the photo library could not hand over, such as an iCloud original that will not download.
/// It is skipped and tried again on the next run.
struct PhotoBackupExportError: Error {}
