import SwiftUI
import Photos
import AVKit

struct ContentView: View {
    @StateObject private var photoService = PhotoLibraryService()
    @State private var isLoading = false
    @State private var composedVideoURL: URL?
    @State private var errorMessage: String?
    
    private var todayFormatted: String {
        let formatter = DateFormatter()
        formatter.dateFormat = "MMMM d"
        return formatter.string(from: Date())
    }
    
    var body: some View {
        ZStack {
            // Background gradient
            LinearGradient(
                colors: [Color(hex: "1a1a2e"), Color(hex: "16213e"), Color(hex: "0f3460")],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .ignoresSafeArea()
            
            VStack(spacing: 0) {
                // Header
                headerView
                
                // Main content
                ScrollView {
                    VStack(spacing: 24) {
                        if photoService.authorizationStatus == .notDetermined {
                            permissionRequestView
                        } else if photoService.authorizationStatus == .authorized || 
                                  photoService.authorizationStatus == .limited {
                            memoryContentView
                        } else {
                            permissionDeniedView
                        }
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 20)
                }
            }
        }
        .preferredColorScheme(.dark)
    }
    
    // MARK: - Header
    private var headerView: some View {
        VStack(spacing: 8) {
            Text("Daily Memories")
                .font(.custom("Avenir-Heavy", size: 32))
                .foregroundColor(.white)
            
            Text(todayFormatted)
                .font(.custom("Avenir-Medium", size: 18))
                .foregroundColor(Color(hex: "e94560"))
        }
        .padding(.top, 60)
        .padding(.bottom, 20)
    }
    
    // MARK: - Permission Request
    private var permissionRequestView: some View {
        VStack(spacing: 24) {
            Image(systemName: "photo.stack")
                .font(.system(size: 80))
                .foregroundColor(Color(hex: "e94560"))
            
            Text("Access Your Memories")
                .font(.custom("Avenir-Heavy", size: 24))
                .foregroundColor(.white)
            
            Text("To create your daily memory videos, we need access to your photo library and favorites.")
                .font(.custom("Avenir-Medium", size: 16))
                .foregroundColor(.white.opacity(0.7))
                .multilineTextAlignment(.center)
                .padding(.horizontal)
            
            Button(action: {
                photoService.requestAuthorization()
            }) {
                HStack {
                    Image(systemName: "lock.open.fill")
                    Text("Grant Access")
                }
                .font(.custom("Avenir-Heavy", size: 18))
                .foregroundColor(.white)
                .padding(.horizontal, 40)
                .padding(.vertical, 16)
                .background(
                    LinearGradient(
                        colors: [Color(hex: "e94560"), Color(hex: "ff6b6b")],
                        startPoint: .leading,
                        endPoint: .trailing
                    )
                )
                .cornerRadius(30)
            }
        }
        .padding(40)
        .background(Color.white.opacity(0.05))
        .cornerRadius(20)
    }
    
    // MARK: - Permission Denied
    private var permissionDeniedView: some View {
        VStack(spacing: 24) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.system(size: 60))
                .foregroundColor(.orange)
            
            Text("Access Denied")
                .font(.custom("Avenir-Heavy", size: 24))
                .foregroundColor(.white)
            
            Text("Please enable photo library access in Settings to use Daily Memories.")
                .font(.custom("Avenir-Medium", size: 16))
                .foregroundColor(.white.opacity(0.7))
                .multilineTextAlignment(.center)
            
            Button(action: {
                if let settingsURL = URL(string: UIApplication.openSettingsURLString) {
                    UIApplication.shared.open(settingsURL)
                }
            }) {
                HStack {
                    Image(systemName: "gear")
                    Text("Open Settings")
                }
                .font(.custom("Avenir-Heavy", size: 18))
                .foregroundColor(.white)
                .padding(.horizontal, 40)
                .padding(.vertical, 16)
                .background(Color(hex: "e94560"))
                .cornerRadius(30)
            }
        }
        .padding(40)
        .background(Color.white.opacity(0.05))
        .cornerRadius(20)
    }
    
    // MARK: - Memory Content
    private var memoryContentView: some View {
        VStack(spacing: 24) {
            if isLoading {
                loadingView
            } else if let videoURL = composedVideoURL {
                videoPlayerView(url: videoURL)
            } else if let error = errorMessage {
                errorView(message: error)
            } else if photoService.todaysVideos.isEmpty {
                noMemoriesView
            } else {
                videosFoundView
            }
        }
        .onAppear {
            if photoService.authorizationStatus == .authorized || 
               photoService.authorizationStatus == .limited {
                photoService.fetchTodaysMemories()
            }
        }
    }
    
    private var loadingView: some View {
        VStack(spacing: 20) {
            ProgressView()
                .progressViewStyle(CircularProgressViewStyle(tint: Color(hex: "e94560")))
                .scaleEffect(1.5)
            
            Text("Creating your memory video...")
                .font(.custom("Avenir-Medium", size: 16))
                .foregroundColor(.white.opacity(0.7))
        }
        .padding(60)
    }
    
    private var noMemoriesView: some View {
        VStack(spacing: 20) {
            Image(systemName: "video.slash")
                .font(.system(size: 60))
                .foregroundColor(.white.opacity(0.5))
            
            Text("No Memories Today")
                .font(.custom("Avenir-Heavy", size: 24))
                .foregroundColor(.white)
            
            Text("You don't have any favorited videos from \(todayFormatted) in previous years.")
                .font(.custom("Avenir-Medium", size: 16))
                .foregroundColor(.white.opacity(0.7))
                .multilineTextAlignment(.center)
        }
        .padding(40)
        .background(Color.white.opacity(0.05))
        .cornerRadius(20)
    }
    
    private var videosFoundView: some View {
        VStack(spacing: 24) {
            // Stats card
            HStack(spacing: 30) {
                VStack {
                    Text("\(photoService.todaysVideos.count)")
                        .font(.custom("Avenir-Heavy", size: 36))
                        .foregroundColor(Color(hex: "e94560"))
                    Text("Videos")
                        .font(.custom("Avenir-Medium", size: 14))
                        .foregroundColor(.white.opacity(0.7))
                }
                
                Rectangle()
                    .fill(Color.white.opacity(0.2))
                    .frame(width: 1, height: 50)
                
                VStack {
                    Text("\(photoService.yearsWithVideos.count)")
                        .font(.custom("Avenir-Heavy", size: 36))
                        .foregroundColor(Color(hex: "e94560"))
                    Text("Years")
                        .font(.custom("Avenir-Medium", size: 14))
                        .foregroundColor(.white.opacity(0.7))
                }
            }
            .padding(30)
            .background(Color.white.opacity(0.05))
            .cornerRadius(20)
            
            // Year badges
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 12) {
                    ForEach(photoService.yearsWithVideos.sorted(), id: \.self) { year in
                        Text(String(year))
                            .font(.custom("Avenir-Heavy", size: 14))
                            .foregroundColor(.white)
                            .padding(.horizontal, 16)
                            .padding(.vertical, 8)
                            .background(Color(hex: "e94560").opacity(0.3))
                            .cornerRadius(20)
                    }
                }
            }
            
            // Create video button
            Button(action: {
                createMemoryVideo()
            }) {
                HStack {
                    Image(systemName: "film.stack")
                    Text("Create Memory Video")
                }
                .font(.custom("Avenir-Heavy", size: 18))
                .foregroundColor(.white)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 18)
                .background(
                    LinearGradient(
                        colors: [Color(hex: "e94560"), Color(hex: "ff6b6b")],
                        startPoint: .leading,
                        endPoint: .trailing
                    )
                )
                .cornerRadius(16)
            }
        }
    }
    
    private func videoPlayerView(url: URL) -> some View {
        VStack(spacing: 20) {
            VideoPlayer(player: AVPlayer(url: url))
                .frame(height: 300)
                .cornerRadius(16)
            
            // Share button
            ShareLink(item: url) {
                HStack {
                    Image(systemName: "square.and.arrow.up")
                    Text("Share Video")
                }
                .font(.custom("Avenir-Heavy", size: 18))
                .foregroundColor(.white)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 18)
                .background(Color(hex: "e94560"))
                .cornerRadius(16)
            }
            
            // Create new button
            Button(action: {
                composedVideoURL = nil
                photoService.fetchTodaysMemories()
            }) {
                Text("Back to Videos")
                    .font(.custom("Avenir-Medium", size: 16))
                    .foregroundColor(.white.opacity(0.7))
            }
        }
    }
    
    private func errorView(message: String) -> some View {
        VStack(spacing: 20) {
            Image(systemName: "exclamationmark.circle")
                .font(.system(size: 50))
                .foregroundColor(.red)
            
            Text("Something went wrong")
                .font(.custom("Avenir-Heavy", size: 20))
                .foregroundColor(.white)
            
            Text(message)
                .font(.custom("Avenir-Medium", size: 14))
                .foregroundColor(.white.opacity(0.7))
                .multilineTextAlignment(.center)
            
            Button(action: {
                errorMessage = nil
                photoService.fetchTodaysMemories()
            }) {
                Text("Try Again")
                    .font(.custom("Avenir-Heavy", size: 16))
                    .foregroundColor(.white)
                    .padding(.horizontal, 30)
                    .padding(.vertical, 12)
                    .background(Color(hex: "e94560"))
                    .cornerRadius(20)
            }
        }
        .padding(30)
        .background(Color.white.opacity(0.05))
        .cornerRadius(20)
    }
    
    // MARK: - Actions
    private func createMemoryVideo() {
        isLoading = true
        errorMessage = nil
        
        Task {
            do {
                let videoComposer = VideoComposerService()
                let url = try await videoComposer.composeMemoryVideo(from: photoService.todaysVideos)
                
                await MainActor.run {
                    composedVideoURL = url
                    isLoading = false
                }
            } catch {
                await MainActor.run {
                    errorMessage = error.localizedDescription
                    isLoading = false
                }
            }
        }
    }
}

// MARK: - Color Extension
extension Color {
    init(hex: String) {
        let hex = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner(string: hex).scanHexInt64(&int)
        let a, r, g, b: UInt64
        switch hex.count {
        case 3:
            (a, r, g, b) = (255, (int >> 8) * 17, (int >> 4 & 0xF) * 17, (int & 0xF) * 17)
        case 6:
            (a, r, g, b) = (255, int >> 16, int >> 8 & 0xFF, int & 0xFF)
        case 8:
            (a, r, g, b) = (int >> 24, int >> 16 & 0xFF, int >> 8 & 0xFF, int & 0xFF)
        default:
            (a, r, g, b) = (255, 0, 0, 0)
        }
        self.init(
            .sRGB,
            red: Double(r) / 255,
            green: Double(g) / 255,
            blue: Double(b) / 255,
            opacity: Double(a) / 255
        )
    }
}

#Preview {
    ContentView()
}

