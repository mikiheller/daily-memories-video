import Foundation
import AVFoundation
import UIKit
import CoreImage
import Photos

/// Service for composing multiple videos into a single memory video with year overlays
class VideoComposerService {
    
    private let imageManager = PHCachingImageManager()
    
    /// Compose multiple memory videos into a single video with year labels
    func composeMemoryVideo(from videos: [MemoryVideo]) async throws -> URL {
        guard !videos.isEmpty else {
            throw PhotoLibraryError.compositionFailed
        }
        
        // Create composition
        let composition = AVMutableComposition()
        
        guard let videoTrack = composition.addMutableTrack(
            withMediaType: .video,
            preferredTrackID: kCMPersistentTrackID_Invalid
        ) else {
            throw PhotoLibraryError.compositionFailed
        }
        
        guard let audioTrack = composition.addMutableTrack(
            withMediaType: .audio,
            preferredTrackID: kCMPersistentTrackID_Invalid
        ) else {
            throw PhotoLibraryError.compositionFailed
        }
        
        var currentTime = CMTime.zero
        var videoInstructions: [AVMutableVideoCompositionLayerInstruction] = []
        var overlayLayers: [(layer: CALayer, timeRange: CMTimeRange, year: Int)] = []
        var renderSize = CGSize(width: 1920, height: 1080) // Default HD
        
        // Process each video
        for video in videos {
            let avAsset = try await getAVAsset(for: video.asset)
            
            // Get tracks
            guard let sourceVideoTrack = try await avAsset.loadTracks(withMediaType: .video).first else {
                continue
            }
            
            let duration = try await avAsset.load(.duration)
            let timeRange = CMTimeRange(start: .zero, duration: duration)
            
            // Get video properties
            let naturalSize = try await sourceVideoTrack.load(.naturalSize)
            let preferredTransform = try await sourceVideoTrack.load(.preferredTransform)
            
            // Calculate actual size considering rotation
            let transformedSize = naturalSize.applying(preferredTransform)
            let actualSize = CGSize(
                width: abs(transformedSize.width),
                height: abs(transformedSize.height)
            )
            
            // Use the largest video size as render size
            if actualSize.width * actualSize.height > renderSize.width * renderSize.height {
                renderSize = actualSize
            }
            
            // Add video track
            try videoTrack.insertTimeRange(timeRange, of: sourceVideoTrack, at: currentTime)
            
            // Add audio track if available
            if let sourceAudioTrack = try await avAsset.loadTracks(withMediaType: .audio).first {
                try audioTrack.insertTimeRange(timeRange, of: sourceAudioTrack, at: currentTime)
            }
            
            // Create layer instruction for this segment
            let layerInstruction = AVMutableVideoCompositionLayerInstruction(assetTrack: videoTrack)
            
            // Apply transform to handle rotation
            let transform = try await calculateTransform(
                for: sourceVideoTrack,
                targetSize: renderSize
            )
            layerInstruction.setTransform(transform, at: currentTime)
            
            // Store overlay info
            overlayLayers.append((
                layer: CALayer(),
                timeRange: CMTimeRange(start: currentTime, duration: duration),
                year: video.year
            ))
            
            currentTime = CMTimeAdd(currentTime, duration)
        }
        
        // Create video composition
        let videoComposition = AVMutableVideoComposition()
        videoComposition.renderSize = renderSize
        videoComposition.frameDuration = CMTime(value: 1, timescale: 30)
        
        // Create main instruction
        let mainInstruction = AVMutableVideoCompositionInstruction()
        mainInstruction.timeRange = CMTimeRange(start: .zero, duration: currentTime)
        
        let layerInstruction = AVMutableVideoCompositionLayerInstruction(assetTrack: videoTrack)
        mainInstruction.layerInstructions = [layerInstruction]
        videoComposition.instructions = [mainInstruction]
        
        // Create overlay with year labels
        let overlayLayer = createOverlayLayer(
            size: renderSize,
            overlayInfo: overlayLayers
        )
        
        let parentLayer = CALayer()
        parentLayer.frame = CGRect(origin: .zero, size: renderSize)
        
        let videoLayer = CALayer()
        videoLayer.frame = CGRect(origin: .zero, size: renderSize)
        
        parentLayer.addSublayer(videoLayer)
        parentLayer.addSublayer(overlayLayer)
        
        videoComposition.animationTool = AVVideoCompositionCoreAnimationTool(
            postProcessingAsVideoLayer: videoLayer,
            in: parentLayer
        )
        
        // Export
        let outputURL = try getOutputURL()
        
        guard let exportSession = AVAssetExportSession(
            asset: composition,
            presetName: AVAssetExportPresetHighestQuality
        ) else {
            throw PhotoLibraryError.exportFailed
        }
        
        exportSession.outputURL = outputURL
        exportSession.outputFileType = .mp4
        exportSession.videoComposition = videoComposition
        
        await exportSession.export()
        
        if exportSession.status == .completed {
            return outputURL
        } else if let error = exportSession.error {
            throw error
        } else {
            throw PhotoLibraryError.exportFailed
        }
    }
    
    /// Get AVAsset from PHAsset
    private func getAVAsset(for asset: PHAsset) async throws -> AVAsset {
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
    
    /// Calculate transform to fit video into target size
    private func calculateTransform(for track: AVAssetTrack, targetSize: CGSize) async throws -> CGAffineTransform {
        let naturalSize = try await track.load(.naturalSize)
        let preferredTransform = try await track.load(.preferredTransform)
        
        // Calculate actual size after transform
        let transformedSize = naturalSize.applying(preferredTransform)
        let actualSize = CGSize(
            width: abs(transformedSize.width),
            height: abs(transformedSize.height)
        )
        
        // Calculate scale to fit
        let scaleX = targetSize.width / actualSize.width
        let scaleY = targetSize.height / actualSize.height
        let scale = min(scaleX, scaleY)
        
        // Calculate centering offset
        let scaledWidth = actualSize.width * scale
        let scaledHeight = actualSize.height * scale
        let offsetX = (targetSize.width - scaledWidth) / 2
        let offsetY = (targetSize.height - scaledHeight) / 2
        
        // Combine transforms
        var finalTransform = preferredTransform
        finalTransform = finalTransform.concatenating(CGAffineTransform(scaleX: scale, y: scale))
        finalTransform = finalTransform.concatenating(CGAffineTransform(translationX: offsetX, y: offsetY))
        
        return finalTransform
    }
    
    /// Create overlay layer with year labels
    private func createOverlayLayer(
        size: CGSize,
        overlayInfo: [(layer: CALayer, timeRange: CMTimeRange, year: Int)]
    ) -> CALayer {
        let overlayLayer = CALayer()
        overlayLayer.frame = CGRect(origin: .zero, size: size)
        overlayLayer.masksToBounds = true
        
        for info in overlayInfo {
            let textLayer = createYearTextLayer(
                year: info.year,
                size: size,
                timeRange: info.timeRange
            )
            overlayLayer.addSublayer(textLayer)
        }
        
        return overlayLayer
    }
    
    /// Create animated text layer for year display
    private func createYearTextLayer(year: Int, size: CGSize, timeRange: CMTimeRange) -> CATextLayer {
        let textLayer = CATextLayer()
        
        // Style the text
        let fontSize: CGFloat = size.height * 0.06
        textLayer.string = String(year)
        textLayer.font = CTFontCreateWithName("Avenir-Heavy" as CFString, fontSize, nil)
        textLayer.fontSize = fontSize
        textLayer.foregroundColor = UIColor.white.cgColor
        textLayer.shadowColor = UIColor.black.cgColor
        textLayer.shadowOffset = CGSize(width: 2, height: 2)
        textLayer.shadowRadius = 4
        textLayer.shadowOpacity = 0.8
        textLayer.alignmentMode = .left
        textLayer.contentsScale = UIScreen.main.scale
        
        // Position in bottom-left corner
        let padding: CGFloat = size.width * 0.05
        let textWidth: CGFloat = 200
        let textHeight: CGFloat = fontSize * 1.5
        
        // Note: Core Animation uses bottom-left origin for video composition
        textLayer.frame = CGRect(
            x: padding,
            y: padding,
            width: textWidth,
            height: textHeight
        )
        
        // Initially hidden
        textLayer.opacity = 0
        
        // Fade in animation
        let fadeIn = CABasicAnimation(keyPath: "opacity")
        fadeIn.fromValue = 0
        fadeIn.toValue = 1
        fadeIn.duration = 0.5
        fadeIn.beginTime = AVCoreAnimationBeginTimeAtZero + timeRange.start.seconds
        fadeIn.fillMode = .forwards
        fadeIn.isRemovedOnCompletion = false
        textLayer.add(fadeIn, forKey: "fadeIn")
        
        // Stay visible animation
        let stayVisible = CABasicAnimation(keyPath: "opacity")
        stayVisible.fromValue = 1
        stayVisible.toValue = 1
        stayVisible.duration = timeRange.duration.seconds - 1.0
        stayVisible.beginTime = AVCoreAnimationBeginTimeAtZero + timeRange.start.seconds + 0.5
        stayVisible.fillMode = .forwards
        stayVisible.isRemovedOnCompletion = false
        textLayer.add(stayVisible, forKey: "stayVisible")
        
        // Fade out animation
        let fadeOut = CABasicAnimation(keyPath: "opacity")
        fadeOut.fromValue = 1
        fadeOut.toValue = 0
        fadeOut.duration = 0.5
        fadeOut.beginTime = AVCoreAnimationBeginTimeAtZero + timeRange.start.seconds + timeRange.duration.seconds - 0.5
        fadeOut.fillMode = .forwards
        fadeOut.isRemovedOnCompletion = false
        textLayer.add(fadeOut, forKey: "fadeOut")
        
        return textLayer
    }
    
    /// Get unique output URL for the composed video
    private func getOutputURL() throws -> URL {
        let documentsPath = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        let dateFormatter = DateFormatter()
        dateFormatter.dateFormat = "yyyy-MM-dd_HH-mm-ss"
        let fileName = "DailyMemory_\(dateFormatter.string(from: Date())).mp4"
        let outputURL = documentsPath.appendingPathComponent(fileName)
        
        // Remove existing file if any
        try? FileManager.default.removeItem(at: outputURL)
        
        return outputURL
    }
}

