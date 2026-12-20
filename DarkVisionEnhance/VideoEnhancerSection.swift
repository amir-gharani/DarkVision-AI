import SwiftUI
import AVFoundation
import AVKit
import CoreImage
import UniformTypeIdentifiers

// MARK: - Video Enhancement ViewModel
@MainActor
final class VideoEnhancerViewModel: ObservableObject {
    @Published var selectedVideoURL: URL?
    @Published var enhancedVideoURL: URL?
    @Published var videoPlayer: AVPlayer?
    @Published var selectedResolution: String = "Same as import"
    @Published var selectedFormat: String = ".MP4"
    @Published var cropToFill: Bool = false
    @Published var progressValue: Int = 0
    @Published var isProcessing: Bool = false
    @Published var statusMessage: String = ""

    let resolutionOptions: [String] = [
        "Same as import",
        "1080p (1920 × 1080)",
        "1080 × 1920",
        "1080 × 1080",
        "2K (2560 × 1440)",
        "4K (3840 × 2160)"
    ]

    let formatOptions: [String] = [".MP4", ".MOV"]

    private var activeExportSession: AVAssetExportSession?
    private var processingTask: Task<Void, Never>?

    func selectVideo() {
        let panel = NSOpenPanel()
        panel.title = "Select a Video"
        panel.allowedContentTypes = [.movie, .video, .mpeg4Movie, .quickTimeMovie]
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false

        if panel.runModal() == .OK, let url = panel.url {
            resetState(keepSelection: false)
            selectedVideoURL = url
            videoPlayer = AVPlayer(url: url)
        }
    }

    func cancelProcessing() {
        activeExportSession?.cancelExport()
        activeExportSession = nil
        processingTask?.cancel()
        processingTask = nil
        isProcessing = false
        progressValue = 0
        statusMessage = "Processing cancelled."
    }

    func resetState(keepSelection: Bool = false) {
        activeExportSession?.cancelExport()
        activeExportSession = nil
        processingTask?.cancel()
        processingTask = nil
        videoPlayer?.pause()
        isProcessing = false
        progressValue = 0
        statusMessage = ""
        enhancedVideoURL = nil

        if !keepSelection {
            videoPlayer = nil
            selectedVideoURL = nil
        } else if let url = selectedVideoURL {
            videoPlayer = AVPlayer(url: url)
        }
    }

    func startEnhancement() {
        guard let sourceURL = selectedVideoURL else {
            statusMessage = "Please select a video first."
            return
        }

        activeExportSession?.cancelExport()
        processingTask?.cancel()
        videoPlayer?.pause()

        enhancedVideoURL = nil
        statusMessage = ""
        progressValue = 10
        isProcessing = true

        let resolution = selectedResolution
        let format = selectedFormat
        let shouldCropToFill = cropToFill

        processingTask = Task {
            do {
                let outputURL = try await Self.renderEnhancedVideo(
                    sourceURL: sourceURL,
                    resolutionOption: resolution,
                    formatOption: format,
                    cropToFill: shouldCropToFill,
                    onSessionCreated: { [weak self] session in
                        Task { @MainActor in
                            self?.activeExportSession = session
                        }
                    },
                    onProgress: { [weak self] progress in
                        Task { @MainActor in
                            self?.progressValue = progress
                        }
                    }
                )

                if Task.isCancelled { return }

                self.activeExportSession = nil
                self.enhancedVideoURL = outputURL
                self.progressValue = 100
                self.isProcessing = false
                self.statusMessage = "Enhancement completed."
                self.videoPlayer = AVPlayer(url: outputURL)
            } catch is CancellationError {
                self.activeExportSession = nil
                self.isProcessing = false
                self.progressValue = 0
                self.statusMessage = "Processing cancelled."
            } catch {
                self.activeExportSession = nil
                self.isProcessing = false
                self.progressValue = 0
                self.statusMessage = "ERROR: \(error.localizedDescription)"
            }
        }
    }

    func saveToDownloads() {
        guard let sourceURL = enhancedVideoURL else {
            statusMessage = "ERROR: No enhanced video available."
            return
        }

        let ext = selectedFormat.lowercased().replacingOccurrences(of: ".", with: "")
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
            statusMessage = "SUCCESS: Saved as \(destURL.lastPathComponent)"
        } catch {
            statusMessage = "ERROR: \(error.localizedDescription)"
        }
    }

    // MARK: - Background Video Rendering
    private nonisolated static func makeTargetSize(for asset: AVAsset, option: String) -> CGSize {
        let track = asset.tracks(withMediaType: .video).first
        let naturalSize = track?.naturalSize ?? CGSize(width: 1280, height: 720)
        let transform = track?.preferredTransform ?? .identity
        let transformedRect = CGRect(origin: .zero, size: naturalSize).applying(transform)

        let originalSize = CGSize(
            width: max(abs(transformedRect.width), 2),
            height: max(abs(transformedRect.height), 2)
        )

        var rawSize: CGSize
        switch option {
        case "Same as import":
            rawSize = originalSize
        case "1080 × 1080":
            rawSize = CGSize(width: 1080, height: 1080)
        case "1080p (1920 × 1080)":
            rawSize = CGSize(width: 1920, height: 1080)
        case "1080 × 1920":
            rawSize = CGSize(width: 1080, height: 1920)
        case "2K (2560 × 1440)":
            rawSize = CGSize(width: 2560, height: 1440)
        case "4K (3840 × 2160)":
            rawSize = CGSize(width: 3840, height: 2160)
        default:
            rawSize = originalSize
        }

        // سقف ایمن برای جلوگیری از پر شدن حافظه روی مک اینتل
        let maxDimension: CGFloat = 1920
        let largestSide = max(rawSize.width, rawSize.height)
        if largestSide > maxDimension {
            let ratio = maxDimension / largestSide
            rawSize = CGSize(width: rawSize.width * ratio, height: rawSize.height * ratio)
        }

        let evenWidth = Int(rawSize.width) - (Int(rawSize.width) % 2)
        let evenHeight = Int(rawSize.height) - (Int(rawSize.height) % 2)
        return CGSize(width: max(evenWidth, 2), height: max(evenHeight, 2))
    }

    private nonisolated static func makeFitTransform(sourceExtent: CGRect, targetSize: CGSize) -> CGAffineTransform {
        let safeW = max(sourceExtent.width, 1)
        let safeH = max(sourceExtent.height, 1)
        let scale = min(targetSize.width / safeW, targetSize.height / safeH)

        let scaledW = safeW * scale
        let scaledH = safeH * scale
        let offsetX = (targetSize.width - scaledW) * 0.5 - sourceExtent.minX * scale
        let offsetY = (targetSize.height - scaledH) * 0.5 - sourceExtent.minY * scale

        return CGAffineTransform(translationX: offsetX, y: offsetY)
            .scaledBy(x: scale, y: scale)
    }

    private nonisolated static func applyEnhancements(
        to image: CIImage,
        renderSize: CGSize,
        cropToFill: Bool
    ) -> CIImage {
        var currentImage = image.clampedToExtent()

        if let sharpen = CIFilter(name: "CISharpenLuminance") {
            sharpen.setValue(currentImage, forKey: kCIInputImageKey)
            sharpen.setValue(0.55, forKey: kCIInputSharpnessKey)
            if let out = sharpen.outputImage {
                currentImage = out
            }
        }

        if let colorControls = CIFilter(name: "CIColorControls") {
            colorControls.setValue(currentImage, forKey: kCIInputImageKey)
            colorControls.setValue(1.06, forKey: kCIInputContrastKey)
            colorControls.setValue(1.04, forKey: kCIInputSaturationKey)
            if let out = colorControls.outputImage {
                currentImage = out
            }
        }

        let finalImage: CIImage
        if cropToFill {
            let inputExtent = currentImage.extent
            let targetAspect = renderSize.width / renderSize.height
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

            let cropped = currentImage.cropped(to: cropRect)
            let scaleX = renderSize.width / max(cropped.extent.width, 1)
            let scaleY = renderSize.height / max(cropped.extent.height, 1)
            let translated = cropped.transformed(
                by: CGAffineTransform(translationX: -cropped.extent.minX, y: -cropped.extent.minY)
            )
            finalImage = translated.transformed(by: CGAffineTransform(scaleX: scaleX, y: scaleY))
        } else {
            let fitTransform = makeFitTransform(sourceExtent: currentImage.extent, targetSize: renderSize)
            finalImage = currentImage.transformed(by: fitTransform)
        }

        let finalBounds = CGRect(x: 0, y: 0, width: renderSize.width, height: renderSize.height)
        return finalImage.cropped(to: finalBounds)
    }

    private nonisolated static func renderEnhancedVideo(
        sourceURL: URL,
        resolutionOption: String,
        formatOption: String,
        cropToFill: Bool,
        onSessionCreated: @Sendable (AVAssetExportSession) -> Void,
        onProgress: @Sendable (Int) -> Void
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
        guard let sourceVideoTrack = asset.tracks(withMediaType: .video).first,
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

        let renderSize = makeTargetSize(for: asset, option: resolutionOption)
        let frameContext = CIContext(options: [
            .useSoftwareRenderer: false,
            .cacheIntermediates: false
        ])

        let videoComposition = AVMutableVideoComposition(asset: composition) { request in
            let outputImage = applyEnhancements(
                to: request.sourceImage,
                renderSize: renderSize,
                cropToFill: cropToFill
            )
            request.finish(with: outputImage, context: frameContext)
        }

        videoComposition.renderSize = renderSize
        let nominalFPS = sourceVideoTrack.nominalFrameRate > 0 ? sourceVideoTrack.nominalFrameRate : 30
        videoComposition.frameDuration = CMTime(
            value: 1,
            timescale: CMTimeScale(min(max(Int32(nominalFPS), 24), 30))
        )

        let preset = (formatOption == ".MOV")
            ? AVAssetExportPresetHighestQuality
            : AVAssetExportPreset1920x1080

        guard let session = AVAssetExportSession(asset: composition, presetName: preset)
                ?? AVAssetExportSession(asset: composition, presetName: AVAssetExportPresetHighestQuality) else {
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

        onSessionCreated(session)
        onProgress(15)

        await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
            session.exportAsynchronously {
                continuation.resume()
            }
        }

        if Task.isCancelled {
            session.cancelExport()
            throw CancellationError()
        }

        switch session.status {
        case .completed:
            return tempURL
        case .cancelled:
            throw CancellationError()
        case .failed:
            throw session.error ?? NSError(
                domain: "DarkVisionVideo",
                code: 3,
                userInfo: [NSLocalizedDescriptionKey: "Video export failed."]
            )
        default:
            throw NSError(
                domain: "DarkVisionVideo",
                code: 4,
                userInfo: [NSLocalizedDescriptionKey: "Unexpected video export status."]
            )
        }
    }
}

// MARK: - Video Enhancer View
struct VideoEnhancerSection: View {
    @StateObject private var vm = VideoEnhancerViewModel()

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Text("Video Enhancer")
                    .font(.title2.bold())
                Spacer()
                if vm.selectedVideoURL != nil {
                    Button("Reset") {
                        vm.resetState(keepSelection: false)
                    }
                    .disabled(vm.isProcessing)
                }
            }

            HStack(spacing: 12) {
                Button("Select Video") {
                    vm.selectVideo()
                }
                .disabled(vm.isProcessing)

                Picker("Resolution", selection: $vm.selectedResolution) {
                    ForEach(vm.resolutionOptions, id: \.self) { option in
                        Text(option).tag(option)
                    }
                }
                .frame(maxWidth: 220)
                .disabled(vm.isProcessing)

                Picker("Format", selection: $vm.selectedFormat) {
                    ForEach(vm.formatOptions, id: \.self) { fmt in
                        Text(fmt).tag(fmt)
                    }
                }
                .frame(width: 110)
                .disabled(vm.isProcessing)

                Toggle("Crop to Fill", isOn: $vm.cropToFill)
                    .disabled(vm.isProcessing)
            }

            if let player = vm.videoPlayer {
                VideoPlayerPreview(player: player)
                    .frame(height: 280)
                    .cornerRadius(12)
            } else {
                RoundedRectangle(cornerRadius: 12)
                    .fill(Color.black.opacity(0.25))
                    .frame(height: 220)
                    .overlay(
                        Text("No video selected")
                            .foregroundStyle(.secondary)
                    )
            }

            if vm.isProcessing || vm.progressValue > 0 {
                VStack(alignment: .leading, spacing: 6) {
                    ProgressView(value: Double(vm.progressValue), total: 100)
                    Text("Progress: \(vm.progressValue)%")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            HStack(spacing: 12) {
                Button("Enhance Video") {
                    vm.startEnhancement()
                }
                .buttonStyle(.borderedProminent)
                .disabled(vm.selectedVideoURL == nil || vm.isProcessing)

                if vm.isProcessing {
                    Button("Cancel", role: .destructive) {
                        vm.cancelProcessing()
                    }
                }

                if vm.enhancedVideoURL != nil {
                    Button("Save to Downloads") {
                        vm.saveToDownloads()
                    }
                    .disabled(vm.isProcessing)
                }
            }

            if !vm.statusMessage.isEmpty {
                Text(vm.statusMessage)
                    .font(.callout)
                    .foregroundStyle(vm.statusMessage.hasPrefix("ERROR") ? .red : .green)
            }
        }
        .padding()
    }
}

// MARK: - AVPlayer Wrapper for SwiftUI
private struct VideoPlayerPreview: NSViewRepresentable {
    let player: AVPlayer

    func makeNSView(context: Context) -> AVPlayerView {
        let view = AVPlayerView()
        view.controlsStyle = .inline
        view.player = player
        return view
    }

    func updateNSView(_ nsView: AVPlayerView, context: Context) {
        if nsView.player !== player {
            nsView.player = player
        }
    }
}

