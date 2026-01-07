import Foundation
import Photos
import UIKit

/// Represents a video from the photo library with its metadata
struct MemoryVideo: Identifiable {
    let id: String
    let asset: PHAsset
    let year: Int
    let date: Date
    
    var formattedDate: String {
        let formatter = DateFormatter()
        formatter.dateFormat = "MMMM d, yyyy"
        return formatter.string(from: date)
    }
}

/// Service for accessing and managing photos/videos from the user's library
@MainActor
class PhotoLibraryService: ObservableObject {
    @Published var authorizationStatus: PHAuthorizationStatus = .notDetermined
    @Published var todaysVideos: [MemoryVideo] = []
    @Published var yearsWithVideos: Set<Int> = []
    
    private let imageManager = PHCachingImageManager()
    
    init() {
        checkAuthorizationStatus()
    }
    
    /// Check the current photo library authorization status
    func checkAuthorizationStatus() {
        authorizationStatus = PHPhotoLibrary.authorizationStatus(for: .readWrite)
    }
    
    /// Request authorization to access the photo library
    func requestAuthorization() {
        PHPhotoLibrary.requestAuthorization(for: .readWrite) { [weak self] status in
            DispatchQueue.main.async {
                self?.authorizationStatus = status
                if status == .authorized || status == .limited {
                    self?.fetchTodaysMemories()
                }
            }
        }
    }
    
    /// Fetch all favorited videos that match today's month and day from any year
    func fetchTodaysMemories() {
        let calendar = Calendar.current
        let today = Date()
        let todayComponents = calendar.dateComponents([.month, .day], from: today)
        
        guard let todayMonth = todayComponents.month,
              let todayDay = todayComponents.day else {
            return
        }
        
        // Fetch all favorited videos
        let fetchOptions = PHFetchOptions()
        fetchOptions.predicate = NSPredicate(format: "favorite == YES AND mediaType == %d", PHAssetMediaType.video.rawValue)
        fetchOptions.sortDescriptors = [NSSortDescriptor(key: "creationDate", ascending: true)]
        
        let fetchResult = PHAsset.fetchAssets(with: fetchOptions)
        
        var matchingVideos: [MemoryVideo] = []
        var years: Set<Int> = []
        
        fetchResult.enumerateObjects { asset, _, _ in
            guard let creationDate = asset.creationDate else { return }
            
            let assetComponents = calendar.dateComponents([.month, .day, .year], from: creationDate)
            
            // Check if the month and day match today
            if assetComponents.month == todayMonth && assetComponents.day == todayDay {
                if let year = assetComponents.year {
                    let video = MemoryVideo(
                        id: asset.localIdentifier,
                        asset: asset,
                        year: year,
                        date: creationDate
                    )
                    matchingVideos.append(video)
                    years.insert(year)
                }
            }
        }
        
        // Sort by year (oldest first)
        matchingVideos.sort { $0.year < $1.year }
        
        self.todaysVideos = matchingVideos
        self.yearsWithVideos = years
    }
    
    /// Get the video URL for a PHAsset
    func getVideoURL(for asset: PHAsset) async throws -> URL {
        return try await withCheckedThrowingContinuation { continuation in
            let options = PHVideoRequestOptions()
            options.version = .current
            options.deliveryMode = .highQualityFormat
            options.isNetworkAccessAllowed = true
            
            imageManager.requestAVAsset(forVideo: asset, options: options) { avAsset, _, info in
                if let urlAsset = avAsset as? AVURLAsset {
                    continuation.resume(returning: urlAsset.url)
                } else if let error = info?[PHImageErrorKey] as? Error {
                    continuation.resume(throwing: error)
                } else {
                    continuation.resume(throwing: PhotoLibraryError.videoNotAvailable)
                }
            }
        }
    }
    
    /// Get AVAsset for composition
    func getAVAsset(for asset: PHAsset) async throws -> AVAsset {
        return try await withCheckedThrowingContinuation { continuation in
            let options = PHVideoRequestOptions()
            options.version = .current
            options.deliveryMode = .highQualityFormat
            options.isNetworkAccessAllowed = true
            
            imageManager.requestAVAsset(forVideo: asset, options: options) { avAsset, _, info in
                if let avAsset = avAsset {
                    continuation.resume(returning: avAsset)
                } else if let error = info?[PHImageErrorKey] as? Error {
                    continuation.resume(throwing: error)
                } else {
                    continuation.resume(throwing: PhotoLibraryError.videoNotAvailable)
                }
            }
        }
    }
}

enum PhotoLibraryError: LocalizedError {
    case videoNotAvailable
    case compositionFailed
    case exportFailed
    
    var errorDescription: String? {
        switch self {
        case .videoNotAvailable:
            return "The video could not be loaded from your library."
        case .compositionFailed:
            return "Failed to compose the memory video."
        case .exportFailed:
            return "Failed to export the final video."
        }
    }
}

