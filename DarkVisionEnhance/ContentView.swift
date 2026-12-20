import SwiftUI
import AppKit
import AVKit
import AVFoundation
import CoreImage
import UniformTypeIdentifiers

struct ContentView: View {

    // MARK: - APP STATES

    @State private var currentPage = 0 // 0: Home, 1: Image Enhancer, 2: Video Enhancer

    // IMAGE STATES
    @State private var selectedImage: NSImage?
    @State private var enhancedImage: NSImage?
    @State private var selectedOutputSize = "Same as import"
    @State private var imageProgressValue = 0
    @State private var isEnhancingImage = false
    @State private var imageSaveStatus = ""
    @State private var comparisonPosition: CGFloat = 0.5
    @State private var imageTask: Task<Void, Never>?

    // VIDEO STATES
    @State private var selectedVideoURL: URL?
    @State private var videoPlayer: AVPlayer?
    @State private var enhancedVideoURL: URL?
    @State private var selectedVideoResolution = "Same as import"
    @State private var selectedVideoFormat = ".MP4"
    @State private var videoProgressValue = 0
    @State private var isEnhancingVideo = false
    @State private var videoSaveStatus = ""
    @State private var videoTask: Task<Void, Never>?

    // MARK: - COLORS, OPTIONS & CI CONTEXT

    private let backgroundColor = Color(red: 0.07, green: 0.07, blue: 0.09)
    private let ciContext = CIContext(options: [.useSoftwareRenderer: false])

    private let outputSizes = [
        "Same as import",
        "1080 × 1080",
        "1080 × 1350",
        "1080 × 1920",
        "4K (2160 × 2160)",
        "5K (5120 × 5120)"
    ]

    private let videoResolutions = [
        "Same as import",
        "1080 × 1080",
        "1080p (1920 × 1080)",
        "1080 × 1920",
        "2K (2560 × 1440)",
        "4K (3840 × 2160)"
    ]

    private let videoFormats = [".MP4", ".MOV"]

    // MARK: - MAIN VIEW

    var body: some View {
        ZStack {
            backgroundColor
                .ignoresSafeArea()

            switch currentPage {
            case 1:
                imageEnhancerPage
            case 2:
                videoEnhancerPage
            default:
                homePage
            }
        }
        .frame(minWidth: 780, minHeight: 500)
        .onDisappear {
            imageTask?.cancel()
            videoTask?.cancel()
            videoPlayer?.pause()
        }
    }

    // MARK: - HOME PAGE

    private var homePage: some View {
        VStack(spacing: 30) {
            Text("DARKVISION")
                .font(.system(size: 32, weight: .bold))
                .foregroundColor(.white)

            Text("AI ENHANCE STUDIO")
                .font(.system(size: 12))
                .foregroundColor(.gray)

            HStack(spacing: 20) {
                Button {
                    currentPage = 1
                } label: {
                    featureCard(
                        title: "IMAGE ENHANCER",
                        subtitle: "Enhance image quality",
                        icon: "photo"
                    )
                }
                .buttonStyle(.plain)

                Button {
                    currentPage = 2
                } label: {
                    featureCard(
                        title: "VIDEO ENHANCER",
                        subtitle: "Enhance video quality",
                        icon: "video"
                    )
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 30)

            Spacer()

            Text("DARKVISION AI © 2026")
                .font(.system(size: 10))
                .foregroundColor(.gray)
                .padding(.bottom, 15)
        }
        .padding(.top, 45)
    }

    // MARK: - VIDEO ENHANCER PAGE

    private var videoEnhancerPage: some View {
        ScrollView {
            VStack(spacing: 25) {
                HStack {
                    Button {
                        videoPlayer?.pause()
                        currentPage = 0
                    } label: {
                        Label("BACK", systemImage: "chevron.left")
                            .foregroundColor(.gray)
                    }
                    .buttonStyle(.plain)

                    Spacer()
                }

                Text("VIDEO ENHANCER")
                    .font(.system(size: 25, weight: .bold))
                    .foregroundColor(.white)

                Text("AI VIDEO QUALITY & RESOLUTION ENHANCEMENT")
                    .font(.system(size: 11))
                    .foregroundColor(.gray)

                videoPreviewSection
                videoSelectionButtons

                if selectedVideoURL != nil {
                    videoOutputSettingsSection
                    videoProgressSection
                    videoEnhanceButton
                }

                if enhancedVideoURL != nil {
                    videoSaveSection
                }

                Spacer(minLength: 20)
            }
            .padding(30)
        }
    }

    private var videoPreviewSection: some View {
        Group {
            if let player = videoPlayer {
                VideoPlayer(player: player)
                    .frame(maxWidth: .infinity)
                    .frame(height: 260)
                    .cornerRadius(12)
                    .overlay(
                        RoundedRectangle(cornerRadius: 12)
                            .stroke(Color.white.opacity(0.1), lineWidth: 1)
                    )
            } else {
                VStack(spacing: 15) {
                    Image(systemName: "video.badge.plus")
                        .font(.system(size: 55))
                        .foregroundColor(.purple)

                    Text("SELECT A VIDEO TO BEGIN")
                        .font(.system(size: 13))
                        .foregroundColor(.gray)
                }
                .frame(maxWidth: .infinity)
                .frame(height: 220)
                .background(Color.white.opacity(0.04))
                .cornerRadius(15)
                .padding(.horizontal, 50)
            }
        }
    }

    private var videoSelectionButtons: some View {
        HStack(spacing: 15) {
            Button {
                selectVideo()
            } label: {
                Label("SELECT VIDEO", systemImage: "film.stack")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundColor(.white)
                    .frame(width: 180, height: 48)
                    .background(Color.purple.opacity(0.8))
                    .cornerRadius(10)
            }
            .buttonStyle(.plain)
            .disabled(isEnhancingVideo)

            if selectedVideoURL != nil {
                Button {
                    resetVideoState()
                } label: {
                    Label("REMOVE VIDEO", systemImage: "trash")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundColor(.white)
                        .frame(width: 160, height: 48)
                        .background(Color.red.opacity(0.75))
                        .cornerRadius(10)
                }
                .buttonStyle(.plain)
                .disabled(isEnhancingVideo)
            }
        }
    }

    private var videoOutputSettingsSection: some View {
        VStack(spacing: 18) {
            Text("VIDEO OUTPUT RESOLUTION")
                .font(.system(size: 13, weight: .bold))
                .foregroundColor(.white)

            HStack(spacing: 10) {
                ForEach(videoResolutions, id: \.self) { res in
                    Button {
                        selectedVideoResolution = res
                    } label: {
                        Text(res)
                            .font(.system(size: 10, weight: .bold))
                            .foregroundColor(selectedVideoResolution == res ? .white : .gray)
                            .frame(maxWidth: .infinity)
                            .frame(height: 50)
                            .background(
                                selectedVideoResolution == res
                                ? Color.purple.opacity(0.8)
                                : Color.white.opacity(0.06)
                            )
                            .cornerRadius(10)
                    }
                    .buttonStyle(.plain)
                    .disabled(isEnhancingVideo)
                }
            }

            Text("OUTPUT FORMAT")
                .font(.system(size: 12, weight: .bold))
                .foregroundColor(.white)

            HStack(spacing: 12) {
                ForEach(videoFormats, id: \.self) { fmt in
                    Button {
                        selectedVideoFormat = fmt
                    } label: {
                        Text(fmt)
                            .font(.system(size: 12, weight: .bold))
                            .foregroundColor(selectedVideoFormat == fmt ? .white : .gray)
                            .frame(width: 120, height: 40)
                            .background(
                                selectedVideoFormat == fmt
                                ? Color.purple.opacity(0.8)
                                : Color.white.opacity(0.06)
                            )
                            .cornerRadius(10)
                    }
                    .buttonStyle(.plain)
                    .disabled(isEnhancingVideo)
                }
            }
        }
        .padding(.horizontal, 10)
    }

    private var videoProgressSection: some View {
        VStack(spacing: 12) {
            HStack {
                Text("AI VIDEO ENHANCEMENT")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundColor(.white)

                Spacer()

                Text("\(videoProgressValue)%")
                    .font(.system(size: 18, weight: .bold))
                    .foregroundColor(.purple)
            }

            GeometryReader { geometry in
                ZStack(alignment: .leading) {
                    RoundedRectangle(cornerRadius: 8)
                        .fill(Color.white.opacity(0.08))

                    RoundedRectangle(cornerRadius: 8)
                        .fill(Color.purple)
                        .frame(width: geometry.size.width * CGFloat(videoProgressValue) / 100)
                }
            }
            .frame(height: 10)

            Text(
                isEnhancingVideo
                ? "Enhancing Video Frames..."
                : videoProgressValue == 100
                    ? "Video Enhancement Completed"
                    : "Ready to Enhance Video"
            )
            .font(.system(size: 11))
            .foregroundColor(.gray)
        }
        .padding(.horizontal, 30)
    }

    private var videoEnhanceButton: some View {
        Button {
            startVideoEnhancement()
        } label: {
            Text(isEnhancingVideo ? "PROCESSING VIDEO..." : "AI ENHANCE VIDEO")
                .font(.system(size: 13, weight: .bold))
                .foregroundColor(.white)
                .frame(width: 240, height: 48)
                .background(Color.purple.opacity(0.8))
                .cornerRadius(10)
        }
        .buttonStyle(.plain)
        .disabled(isEnhancingVideo)
        .opacity(isEnhancingVideo ? 0.6 : 1.0)
    }

    private var videoSaveSection: some View {
        VStack(spacing: 16) {
            Text("ENHANCED VIDEO READY")
                .font(.system(size: 13, weight: .bold))
                .foregroundColor(.purple)

            Text("OUTPUT: \(selectedVideoResolution) • \(selectedVideoFormat)")
                .font(.system(size: 11))
                .foregroundColor(.gray)

            Button {
                saveEnhancedVideo()
            } label: {
                Label("SAVE TO DOWNLOADS", systemImage: "square.and.arrow.down")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundColor(.white)
                    .frame(width: 230, height: 48)
                    .background(Color.purple.opacity(0.85))
                    .cornerRadius(10)
            }
            .buttonStyle(.plain)

            if !videoSaveStatus.isEmpty {
                Text(videoSaveStatus)
                    .font(.system(size: 11))
                    .foregroundColor(videoSaveStatus.hasPrefix("SUCCESS") ? .green : .red)
                    .multilineTextAlignment(.center)
            }
        }
        .padding(22)
        .frame(maxWidth: 420)
        .background(Color.white.opacity(0.04))
        .cornerRadius(15)
        .overlay(
            RoundedRectangle(cornerRadius: 15)
                .stroke(Color.purple.opacity(0.7), lineWidth: 1.5)
        )
    }

    // MARK: - VIDEO ACTIONS

    private func selectVideo() {
        let panel = NSOpenPanel()
        panel.title = "Select a Video"
        panel.allowedContentTypes = [.movie, .video, .mpeg4Movie, .quickTimeMovie]
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false

        if panel.runModal() == .OK, let url = panel.url {
            resetVideoState()
            selectedVideoURL = url
            videoPlayer = AVPlayer(url: url)
        }
    }

    private func resetVideoState() {
        videoTask?.cancel()
        videoPlayer?.pause()
        videoPlayer = nil
        selectedVideoURL = nil
        enhancedVideoURL = nil
        videoProgressValue = 0
        isEnhancingVideo = false
        videoSaveStatus = ""
    }

    private func startVideoEnhancement() {
        guard let sourceURL = selectedVideoURL else { return }

        videoTask?.cancel()
        videoPlayer?.pause()
        enhancedVideoURL = nil
        videoSaveStatus = ""
        videoProgressValue = 5
        isEnhancingVideo = true

        let chosenResolution = selectedVideoResolution
        let chosenFormat = selectedVideoFormat

        videoTask = Task {
            await MainActor.run { videoProgressValue = 25 }

            do {
                let outputURL = try await enhanceVideoAsset(
                    sourceURL: sourceURL,
                    resolutionOption: chosenResolution,
                    formatOption: chosenFormat
                ) { progress in
                    Task { @MainActor in
                        let mapped = 25 + Int(progress * 75)
                        videoProgressValue = min(max(mapped, 25), 100)
                    }
                }

                if Task.isCancelled { return }
                await MainActor.run {
                    enhancedVideoURL = outputURL
                    videoProgressValue = 100
                    isEnhancingVideo = false
                    videoPlayer = AVPlayer(url: outputURL)
                }
            } catch {
                if Task.isCancelled { return }
                await MainActor.run {
                    isEnhancingVideo = false
                    videoSaveStatus = "ERROR: \(error.localizedDescription)"
                }
            }
        }
    }

    private func targetVideoSize(for asset: AVAsset, option: String) -> CGSize {
        let track = asset.tracks(withMediaType: .video).first
        let naturalSize = track?.naturalSize ?? CGSize(width: 1920, height: 1080)
        let transform = track?.preferredTransform ?? .identity
        let transformedRect = CGRect(origin: .zero, size: naturalSize).applying(transform)
        let originalSize = CGSize(
            width: max(abs(transformedRect.width), 1),
            height: max(abs(transformedRect.height), 1)
        )

        if option == "Same as import" {
            return originalSize
        }

        switch option {
        case "1080 × 1080":
            return CGSize(width: 1080, height: 1080)
        case "1080p (1920 × 1080)":
            return CGSize(width: 1920, height: 1080)
        case "1080 × 1920":
            return CGSize(width: 1080, height: 1920)
        case "2K (2560 × 1440)":
            return CGSize(width: 2560, height: 1440)
        case "4K (3840 × 2160)":
            return CGSize(width: 3840, height: 2160)
        default:
            return originalSize
        }
    }

    private func enhanceVideoAsset(
        sourceURL: URL,
        resolutionOption: String,
        formatOption: String,
        onProgress: @escaping (Float) -> Void
    ) async throws -> URL {
        let asset = AVURLAsset(url: sourceURL)
        let fileType: AVFileType = (formatOption == ".MOV") ? .mov : .mp4
        let ext = (formatOption == ".MOV") ? "mov" : "mp4"

        let tempURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("DarkVision_Temp_\(UUID().uuidString).\(ext)")

        if FileManager.default.fileExists(atPath: tempURL.path) {
            try? FileManager.default.removeItem(at: tempURL)
        }

        let composition = AVMutableComposition()
        let videoTracks = asset.tracks(withMediaType: .video)
        guard let sourceVideoTrack = videoTracks.first,
              let compVideoTrack = composition.addMutableTrack(
                withMediaType: .video,
                preferredTrackID: kCMPersistentTrackID_Invalid
              ) else {
            throw NSError(
                domain: "DarkVisionVideo",
                code: 1,
                userInfo: [NSLocalizedDescriptionKey: "Unable to read video track."]
            )
        }

        let timeRange = CMTimeRange(start: .zero, duration: asset.duration)
        try compVideoTrack.insertTimeRange(timeRange, of: sourceVideoTrack, at: .zero)
        compVideoTrack.preferredTransform = sourceVideoTrack.preferredTransform

        if let sourceAudioTrack = asset.tracks(withMediaType: .audio).first,
           let compAudioTrack = composition.addMutableTrack(
                withMediaType: .audio,
                preferredTrackID: kCMPersistentTrackID_Invalid
           ) {
            try? compAudioTrack.insertTimeRange(timeRange, of: sourceAudioTrack, at: .zero)
        }

        let renderSize = targetVideoSize(for: asset, option: resolutionOption)
        let localContext = ciContext

        let videoComposition = AVMutableVideoComposition(asset: composition) { request in
            let sourceCI = request.sourceImage.clampedToExtent()
            let inputExtent = request.sourceImage.extent

            // 1. افزایش وضوح و جزئیات فریم
            var processedCI = sourceCI
            if let sharpen = CIFilter(name: "CISharpenLuminance") {
                sharpen.setValue(processedCI, forKey: kCIInputImageKey)
                sharpen.setValue(0.40, forKey: kCIInputSharpnessKey)
                if let out = sharpen.outputImage {
                    processedCI = out
                }
            }

            // 2. بهبود کنتراست و شفافیت رنگ
            if let color = CIFilter(name: "CIColorControls") {
                color.setValue(processedCI, forKey: kCIInputImageKey)
                color.setValue(1.05, forKey: kCIInputContrastKey)
                color.setValue(1.04, forKey: kCIInputSaturationKey)
                color.setValue(0.01, forKey: kCIInputBrightnessKey)
                if let out = color.outputImage {
                    processedCI = out
                }
            }

            // 3. برش مرکز متناسب با نسبت ابعاد خروجی و مقیاس‌دهی به رزولوشن مقصد
            let targetW = renderSize.width
            let targetH = renderSize.height
            let targetAspect = targetW / targetH
            let sourceAspect = max(inputExtent.width, 1) / max(inputExtent.height, 1)

            var cropRect = inputExtent
            if sourceAspect > targetAspect {
                let newW = inputExtent.height * targetAspect
                cropRect = CGRect(
                    x: inputExtent.midX - newW / 2,
                    y: inputExtent.minY,
                    width: newW,
                    height: inputExtent.height
                )
            } else if sourceAspect < targetAspect {
                let newH = inputExtent.width / targetAspect
                cropRect = CGRect(
                    x: inputExtent.minX,
                    y: inputExtent.midY - newH / 2,
                    width: inputExtent.width,
                    height: newH
                )
            }

            let cropped = processedCI.cropped(to: cropRect)
            let scaleX = targetW / max(cropped.extent.width, 1)
            let scaleY = targetH / max(cropped.extent.height, 1)

            let translatedToOrigin = cropped.transformed(
                by: CGAffineTransform(translationX: -cropped.extent.minX, y: -cropped.extent.minY)
            )
            let scaled = translatedToOrigin.transformed(
                by: CGAffineTransform(scaleX: scaleX, y: scaleY)
            )

            let finalBounds = CGRect(x: 0, y: 0, width: targetW, height: targetH)
            request.finish(with: scaled.cropped(to: finalBounds), context: localContext)
        }

        videoComposition.renderSize = renderSize
        let nominalFPS = sourceVideoTrack.nominalFrameRate > 0 ? sourceVideoTrack.nominalFrameRate : 30
        videoComposition.frameDuration = CMTime(value: 1, timescale: CMTimeScale(min(max(Int32(nominalFPS), 24), 60)))

        let presetName: String
        if formatOption == ".MOV" {
            presetName = AVAssetExportPresetHighestQuality
        } else if renderSize.width >= 3840 || renderSize.height >= 2160 {
            presetName = AVAssetExportPresetHEVC3840x2160
        } else if renderSize.width >= 1920 || renderSize.height >= 1920 {
            presetName = AVAssetExportPreset1920x1080
        } else {
            presetName = AVAssetExportPreset1280x720
        }

        let exportSession: AVAssetExportSession?
        if let session = AVAssetExportSession(asset: composition, presetName: presetName) {
            exportSession = session
        } else {
            exportSession = AVAssetExportSession(asset: composition, presetName: AVAssetExportPresetHighestQuality)
        }

        guard let session = exportSession else {
            throw NSError(
                domain: "DarkVisionVideo",
                code: 2,
                userInfo: [NSLocalizedDescriptionKey: "Failed to create video export session."]
            )
        }

        session.outputURL = tempURL
        session.outputFileType = fileType
        session.videoComposition = videoComposition
        session.shouldOptimizeForNetworkUse = (formatOption == ".MP4")

        return try await withCheckedThrowingContinuation { continuation in
            let progressTimer = Timer.scheduledTimer(withTimeInterval: 0.2, repeats: true) { _ in
                onProgress(session.progress)
            }

            session.exportAsynchronously {
                progressTimer.invalidate()
                switch session.status {
                case .completed:
                    continuation.resume(returning: tempURL)
                case .failed:
                    continuation.resume(
                        throwing: session.error ?? NSError(
                            domain: "DarkVisionVideo",
                            code: 3,
                            userInfo: [NSLocalizedDescriptionKey: "Video export failed."]
                        )
                    )
                case .cancelled:
                    continuation.resume(
                        throwing: NSError(
                            domain: "DarkVisionVideo",
                            code: 4,
                            userInfo: [NSLocalizedDescriptionKey: "Video export was cancelled."]
                        )
                    )
                default:
                    continuation.resume(
                        throwing: NSError(
                            domain: "DarkVisionVideo",
                            code: 5,
                            userInfo: [NSLocalizedDescriptionKey: "Unexpected export status."]
                        )
                    )
                }
            }
        }
    }

    private func saveEnhancedVideo() {
        guard let sourceURL = enhancedVideoURL else {
            videoSaveStatus = "ERROR: No enhanced video available."
            return
        }

        let ext = selectedVideoFormat.lowercased().replacingOccurrences(of: ".", with: "")
        let downloadsURL = FileManager.default.urls(for: .downloadsDirectory, in: .userDomainMask)[0]
        let baseName = "DarkVision_Video_Enhanced"
        var destURL = downloadsURL.appendingPathComponent("\(baseName).\(ext)")
        var counter = 1

        while FileManager.default.fileExists(atPath: destURL.path) {
            destURL = downloadsURL.appendingPathComponent("\(baseName)_\(counter).\(ext)")
            counter += 1
        }

        do {
            try FileManager.default.copyItem(at: sourceURL, to: destURL)
            videoSaveStatus = "SUCCESS: Saved as \(destURL.lastPathComponent)"
        } catch {
            videoSaveStatus = "ERROR: \(error.localizedDescription)"
        }
    }

    // MARK: - IMAGE ENHANCER PAGE

    private var imageEnhancerPage: some View {
        ScrollView {
            VStack(spacing: 25) {
                HStack {
                    Button {
                        currentPage = 0
                    } label: {
                        Label("BACK", systemImage: "chevron.left")
                            .foregroundColor(.gray)
                    }
                    .buttonStyle(.plain)

                    Spacer()
                }

                Text("IMAGE ENHANCER")
                    .font(.system(size: 25, weight: .bold))
                    .foregroundColor(.white)

                Text("AI IMAGE QUALITY ENHANCEMENT")
                    .font(.system(size: 11))
                    .foregroundColor(.gray)

                if selectedImage != nil {
                    comparisonView
                } else {
                    emptyImagePlaceholder
                }

                imageSelectionButtons

                if selectedImage != nil {
                    outputFormatSection
                    progressSection
                    enhanceActionButton
                }

                if let image = enhancedImage {
                    enhancedPreviewSection(image: image)
                }

                Spacer(minLength: 20)
            }
            .padding(30)
        }
    }

    private var emptyImagePlaceholder: some View {
        VStack(spacing: 15) {
            Image(systemName: "photo.badge.plus")
                .font(.system(size: 55))
                .foregroundColor(.purple)

            Text("SELECT AN IMAGE TO BEGIN")
                .font(.system(size: 13))
                .foregroundColor(.gray)
        }
        .frame(maxWidth: .infinity)
        .frame(height: 220)
        .background(Color.white.opacity(0.04))
        .cornerRadius(15)
        .padding(.horizontal, 50)
    }

    private var imageSelectionButtons: some View {
        HStack(spacing: 15) {
            Button {
                selectImage()
            } label: {
                Label("SELECT IMAGE", systemImage: "folder")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundColor(.white)
                    .frame(width: 180, height: 48)
                    .background(Color.purple.opacity(0.8))
                    .cornerRadius(10)
            }
            .buttonStyle(.plain)
            .disabled(isEnhancingImage)

            if selectedImage != nil {
                Button {
                    resetImageState()
                } label: {
                    Label("REMOVE IMAGE", systemImage: "trash")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundColor(.white)
                        .frame(width: 160, height: 48)
                        .background(Color.red.opacity(0.75))
                        .cornerRadius(10)
                }
                .buttonStyle(.plain)
                .disabled(isEnhancingImage)
            }
        }
    }

    private var outputFormatSection: some View {
        VStack(spacing: 15) {
            Text("INSTAGRAM OUTPUT FORMAT")
                .font(.system(size: 13, weight: .bold))
                .foregroundColor(.white)

            HStack(spacing: 10) {
                ForEach(outputSizes, id: \.self) { size in
                    Button {
                        selectedOutputSize = size
                    } label: {
                        Text(size)
                            .font(.system(size: 10, weight: .bold))
                            .foregroundColor(selectedOutputSize == size ? .white : .gray)
                            .frame(maxWidth: .infinity)
                            .frame(height: 55)
                            .background(
                                selectedOutputSize == size
                                ? Color.purple.opacity(0.8)
                                : Color.white.opacity(0.06)
                            )
                            .cornerRadius(10)
                    }
                    .buttonStyle(.plain)
                    .disabled(isEnhancingImage)
                }
            }
        }
        .padding(.horizontal, 10)
    }

    private var progressSection: some View {
        VStack(spacing: 12) {
            HStack {
                Text("AI IMAGE ENHANCEMENT")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundColor(.white)

                Spacer()

                Text("\(imageProgressValue)%")
                    .font(.system(size: 18, weight: .bold))
                    .foregroundColor(.purple)
            }

            GeometryReader { geometry in
                ZStack(alignment: .leading) {
                    RoundedRectangle(cornerRadius: 8)
                        .fill(Color.white.opacity(0.08))

                    RoundedRectangle(cornerRadius: 8)
                        .fill(Color.purple)
                        .frame(width: geometry.size.width * CGFloat(imageProgressValue) / 100)
                }
            }
            .frame(height: 10)

            Text(
                isEnhancingImage
                ? "Enhancing Image Details..."
                : imageProgressValue == 100
                    ? "Enhancement Completed"
                    : "Ready to Enhance"
            )
            .font(.system(size: 11))
            .foregroundColor(.gray)
        }
        .padding(.horizontal, 30)
    }

    private var enhanceActionButton: some View {
        Button {
            startImageEnhancement()
        } label: {
            Text(isEnhancingImage ? "PROCESSING..." : "AI ENHANCE")
                .font(.system(size: 13, weight: .bold))
                .foregroundColor(.white)
                .frame(width: 220, height: 48)
                .background(Color.purple.opacity(0.8))
                .cornerRadius(10)
        }
        .buttonStyle(.plain)
        .disabled(isEnhancingImage)
        .opacity(isEnhancingImage ? 0.6 : 1.0)
    }

    private func enhancedPreviewSection(image: NSImage) -> some View {
        VStack(spacing: 20) {
            Text("ENHANCED IMAGE READY")
                .font(.system(size: 13, weight: .bold))
                .foregroundColor(.purple)

            Image(nsImage: image)
                .resizable()
                .aspectRatio(contentMode: .fit)
                .frame(maxWidth: 400, maxHeight: 220)
                .cornerRadius(12)

            Text("OUTPUT: \(selectedOutputSize)")
                .font(.system(size: 11))
                .foregroundColor(.gray)

            VStack(spacing: 18) {
                Text("SAVE ENHANCED IMAGE")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundColor(.white)

                VStack(spacing: 20) {
                    Text("Choose Your Destiny 😅")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundColor(.purple)

                    HStack(spacing: 15) {
                        Button {
                            saveEnhancedImage(asJPEG: true)
                        } label: {
                            Text(".JPG")
                                .font(.system(size: 15, weight: .bold))
                                .foregroundColor(.white)
                                .frame(maxWidth: .infinity)
                                .frame(height: 48)
                                .background(Color.purple.opacity(0.8))
                                .cornerRadius(10)
                        }
                        .buttonStyle(.plain)

                        Button {
                            saveEnhancedImage(asJPEG: false)
                        } label: {
                            Text(".PNG")
                                .font(.system(size: 15, weight: .bold))
                                .foregroundColor(.white)
                                .frame(maxWidth: .infinity)
                                .frame(height: 48)
                                .background(Color.purple.opacity(0.8))
                                .cornerRadius(10)
                        }
                        .buttonStyle(.plain)
                    }

                    if !imageSaveStatus.isEmpty {
                        Text(imageSaveStatus)
                            .font(.system(size: 11))
                            .foregroundColor(imageSaveStatus.hasPrefix("SUCCESS") ? .green : .red)
                            .multilineTextAlignment(.center)
                    }
                }
                .padding(22)
                .frame(maxWidth: 400)
                .background(Color.white.opacity(0.04))
                .cornerRadius(15)
                .overlay(
                    RoundedRectangle(cornerRadius: 15)
                        .stroke(Color.purple.opacity(0.7), lineWidth: 1.5)
                )
            }
        }
    }

    // MARK: - BEFORE / AFTER COMPARISON

    private var comparisonView: some View {
        GeometryReader { geometry in
            ZStack {
                if let afterImage = enhancedImage {
                    Image(nsImage: afterImage)
                        .resizable()
                        .scaledToFill()
                        .frame(width: geometry.size.width, height: geometry.size.height)
                        .clipped()
                }

                if let beforeImage = selectedImage {
                    Image(nsImage: beforeImage)
                        .resizable()
                        .scaledToFill()
                        .frame(width: geometry.size.width, height: geometry.size.height)
                        .clipped()
                        .mask(
                            HStack(spacing: 0) {
                                Rectangle()
                                    .frame(width: geometry.size.width * comparisonPosition)
                                Spacer(minLength: 0)
                            }
                        )
                }

                VStack {
                    HStack {
                        Text("BEFORE")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundColor(.white)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 7)
                            .background(Color.black.opacity(0.7))
                            .cornerRadius(6)

                        Spacer()

                        Text("AFTER")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundColor(.white)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 7)
                            .background(Color.black.opacity(0.7))
                            .cornerRadius(6)
                    }
                    Spacer()
                }
                .padding(12)

                Rectangle()
                    .fill(Color.white)
                    .frame(width: 2)
                    .position(x: geometry.size.width * comparisonPosition, y: geometry.size.height / 2)

                Image(systemName: "arrow.left.and.right")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundColor(.white)
                    .frame(width: 38, height: 38)
                    .background(Color.purple)
                    .clipShape(Circle())
                    .overlay(Circle().stroke(Color.white, lineWidth: 2))
                    .position(x: geometry.size.width * comparisonPosition, y: geometry.size.height / 2)
            }
            .cornerRadius(12)
            .clipped()
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { value in
                        comparisonPosition = min(max(value.location.x / geometry.size.width, 0.0), 1.0)
                    }
            )
        }
        .frame(height: 260)
    }

    // MARK: - IMAGE ACTIONS

    private func selectImage() {
        let panel = NSOpenPanel()
        panel.title = "Select an Image"
        panel.allowedContentTypes = [.image]
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false

        if panel.runModal() == .OK,
           let url = panel.url,
           let image = NSImage(contentsOf: url) {
            resetImageState()
            selectedImage = image
        }
    }

    private func resetImageState() {
        imageTask?.cancel()
        selectedImage = nil
        enhancedImage = nil
        imageProgressValue = 0
        isEnhancingImage = false
        imageSaveStatus = ""
        comparisonPosition = 0.5
    }

    private func startImageEnhancement() {
        guard let image = selectedImage else { return }

        imageTask?.cancel()
        imageProgressValue = 0
        enhancedImage = nil
        imageSaveStatus = ""
        isEnhancingImage = true

        imageTask = Task {
            await MainActor.run { imageProgressValue = 25 }
            try? await Task.sleep(nanoseconds: 150_000_000)
            if Task.isCancelled { return }

            await MainActor.run { imageProgressValue = 65 }
            let resultImage = await processImageWithEngine(image)
            if Task.isCancelled { return }

            await MainActor.run {
                imageProgressValue = 100
                enhancedImage = resultImage
                isEnhancingImage = false
            }
        }
    }

    private func processImageWithEngine(_ image: NSImage) async -> NSImage {
        return await Task.detached(priority: .userInitiated) {
            guard let cgImage = image.cgImage(forProposedRect: nil, context: nil, hints: nil) else {
                return image
            }

            let ciImage = CIImage(cgImage: cgImage)
            var currentImage = ciImage

            // 1. افزایش وضوح و جزئیات لبه‌ها
            if let sharpenFilter = CIFilter(name: "CISharpenLuminance") {
                sharpenFilter.setValue(currentImage, forKey: kCIInputImageKey)
                sharpenFilter.setValue(0.45, forKey: kCIInputSharpnessKey)
                if let output = sharpenFilter.outputImage {
                    currentImage = output
                }
            }

            // 2. تنظیم ظریف کنتراست، اشباع رنگ و روشنایی
            if let colorFilter = CIFilter(name: "CIColorControls") {
                colorFilter.setValue(currentImage, forKey: kCIInputImageKey)
                colorFilter.setValue(1.06, forKey: kCIInputContrastKey)
                colorFilter.setValue(1.05, forKey: kCIInputSaturationKey)
                colorFilter.setValue(0.01, forKey: kCIInputBrightnessKey)
                if let output = colorFilter.outputImage {
                    currentImage = output
                }
            }

            guard let renderedCG = ciContext.createCGImage(currentImage, from: ciImage.extent) else {
                return image
            }

            let size = NSSize(width: renderedCG.width, height: renderedCG.height)
            return NSImage(cgImage: renderedCG, size: size)
        }.value
    }

    private func targetDimensions() -> (width: Int, height: Int) {
        if selectedOutputSize == "Same as import",
           let image = selectedImage,
           let cgImg = image.cgImage(forProposedRect: nil, context: nil, hints: nil) {
            return (cgImg.width, cgImg.height)
        }

        switch selectedOutputSize {
        case "1080 × 1080": return (1080, 1080)
        case "1080 × 1350": return (1080, 1350)
        case "1080 × 1920": return (1080, 1920)
        case "4K (2160 × 2160)": return (2160, 2160)
        case "5K (5120 × 5120)": return (5120, 5120)
        default: return (1080, 1080)
        }
    }

    private func resizedBitmap(from image: NSImage, width: Int, height: Int) -> NSBitmapImageRep? {
        guard let originalImage = image.cgImage(forProposedRect: nil, context: nil, hints: nil) else {
            return nil
        }

        let sourceWidth = CGFloat(originalImage.width)
        let sourceHeight = CGFloat(originalImage.height)
        let targetAspect = CGFloat(width) / CGFloat(height)
        let sourceAspect = sourceWidth / sourceHeight

        let cropRect: CGRect
        if sourceAspect > targetAspect {
            let cropWidth = sourceHeight * targetAspect
            cropRect = CGRect(
                x: (sourceWidth - cropWidth) / 2,
                y: 0,
                width: cropWidth,
                height: sourceHeight
            )
        } else {
            let cropHeight = sourceWidth / targetAspect
            cropRect = CGRect(
                x: 0,
                y: (sourceHeight - cropHeight) / 2,
                width: sourceWidth,
                height: cropHeight
            )
        }

        guard let croppedImage = originalImage.cropping(to: cropRect.integral),
              let context = CGContext(
                data: nil,
                width: width,
                height: height,
                bitsPerComponent: 8,
                bytesPerRow: 0,
                space: CGColorSpaceCreateDeviceRGB(),
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
              ) else {
            return nil
        }

        context.interpolationQuality = .high
        context.draw(croppedImage, in: CGRect(x: 0, y: 0, width: width, height: height))

        guard let resizedImage = context.makeImage() else {
            return nil
        }

        return NSBitmapImageRep(cgImage: resizedImage)
    }

    private func saveEnhancedImage(asJPEG: Bool) {
        guard let image = enhancedImage else {
            imageSaveStatus = "ERROR: No image available."
            return
        }

        let dims = targetDimensions()
        guard let bitmap = resizedBitmap(from: image, width: dims.width, height: dims.height) else {
            imageSaveStatus = "ERROR: Image resizing failed."
            return
        }

        let outputData: Data?
        let fileExtension: String

        if asJPEG {
            outputData = bitmap.representation(using: .jpeg, properties: [.compressionFactor: 0.95])
            fileExtension = "jpg"
        } else {
            outputData = bitmap.representation(using: .png, properties: [:])
            fileExtension = "png"
        }

        guard let finalData = outputData else {
            imageSaveStatus = "ERROR: \(asJPEG ? "JPEG" : "PNG") conversion failed."
            return
        }

        let downloadsURL = FileManager.default.urls(for: .downloadsDirectory, in: .userDomainMask)[0]
        let baseName = "DarkVision_Enhanced"
        var fileURL = downloadsURL.appendingPathComponent("\(baseName).\(fileExtension)")
        var counter = 1

        while FileManager.default.fileExists(atPath: fileURL.path) {
            fileURL = downloadsURL.appendingPathComponent("\(baseName)_\(counter).\(fileExtension)")
            counter += 1
        }

        do {
            try finalData.write(to: fileURL, options: .atomic)
            imageSaveStatus = "SUCCESS: \(dims.width) × \(dims.height) saved!"
        } catch {
            imageSaveStatus = "ERROR: \(error.localizedDescription)"
        }
    }

    private func featureCard(title: String, subtitle: String, icon: String) -> some View {
        VStack(spacing: 18) {
            Image(systemName: icon)
                .font(.system(size: 42))
                .foregroundColor(.purple)

            Text(title)
                .font(.system(size: 15, weight: .bold))
                .foregroundColor(.white)

            Text(subtitle)
                .font(.system(size: 12))
                .foregroundColor(.gray)
        }
        .frame(maxWidth: .infinity)
        .frame(height: 220)
        .background(Color.white.opacity(0.06))
        .cornerRadius(16)
        .overlay(
            RoundedRectangle(cornerRadius: 16)
                .stroke(Color.white.opacity(0.1), lineWidth: 1)
        )
    }
}
