import Foundation

public enum MoveNaming {
    /// Observed maximum component length on APFS, in bytes.
    public static let maximumComponentBytes = 255

    public static func timestampSuffix(for date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(secondsFromGMT: 0)
        formatter.dateFormat = "yyyyMMdd-HHmmss"
        return formatter.string(from: date)
    }

    /// Splits a filename into stem and extension. A leading dot belongs to the
    /// stem, so `.gitignore` stays `.gitignore` instead of becoming `.gitignore`
    /// with an empty extension.
    public static func split(_ name: String) -> (stem: String, extension: String?) {
        let nsName = name as NSString
        let ext = nsName.pathExtension
        guard !ext.isEmpty else { return (name, nil) }
        let stem = nsName.deletingPathExtension
        return (stem, ext)
    }

    /// `attempt == 0` is the plain name. Attempt 1 inserts the timestamp before
    /// the extension; later attempts add a numeric discriminator.
    public static func candidateName(originalName: String, attempt: Int, date: Date) -> String {
        guard attempt > 0 else { return originalName }
        let (stem, ext) = split(originalName)
        let stamp = timestampSuffix(for: date)
        var base = "\(stem)-\(stamp)"
        if attempt > 1 { base += "-\(attempt)" }
        let candidate: String
        if let ext, !ext.isEmpty {
            candidate = "\(base).\(ext)"
        } else {
            candidate = base
        }
        return fit(candidate, originalName: originalName)
    }

    /// Truncates the stem — never the extension — until the UTF-8 encoding fits
    /// within the file system's per-component limit.
    public static func fit(
        _ name: String,
        originalName: String,
        maximumBytes: Int = maximumComponentBytes
    ) -> String {
        guard name.utf8.count > maximumBytes else { return name }
        let (stem, ext) = split(name)
        let suffix = ext.map { ".\($0)" } ?? ""
        let budget = maximumBytes - suffix.utf8.count
        guard budget > 0 else {
            // Pathological extension; fall back to the original stem truncated.
            let originalStem = split(originalName).stem
            var truncated = ""
            for character in originalStem {
                if (truncated + String(character)).utf8.count > maximumBytes { break }
                truncated.append(character)
            }
            return truncated.isEmpty ? "file" : truncated
        }
        var truncated = ""
        for character in stem {
            if (truncated + String(character)).utf8.count > budget { break }
            truncated.append(character)
        }
        if truncated.isEmpty { truncated = "file" }
        return truncated + suffix
    }
}
