import Foundation
import SwiftUI
import UIKit
import AVKit
import AVFoundation
import CoreMedia
import CoreVideo
import Observation

// MARK: - SwiftUI -> IOSurface CVPixelBuffer -> CMSampleBuffer Converter

enum FloatingSampleBufferConverter {
    /// Renders a `FloatingOverlaySnapshot` into an IOSurface-backed `CMSampleBuffer`
    /// ready for cross-process PiP display via `AVSampleBufferDisplayLayer`.
    @MainActor
    static func makeSampleBuffer(
        from snapshot: FloatingOverlaySnapshot,
        presentationTime: CMTime = .zero,
        scale: CGFloat = 2.0
    ) -> (buffer: CMSampleBuffer, pixelSize: CGSize)? {
        let view = FloatingOverlayCardView(snapshot: snapshot)
        let renderer = ImageRenderer(content: view)
        renderer.scale = scale
        renderer.isOpaque = true

        guard let cgImage = renderer.cgImage else { return nil }

        // Ensure even pixel dimensions for CoreVideo / AVKit hardware scaler compatibility.
        let width = cgImage.width & ~1
        let height = cgImage.height & ~1
        guard width > 0, height > 0 else { return nil }

        let attributes: [CFString: Any] = [
            kCVPixelBufferCGImageCompatibilityKey: true,
            kCVPixelBufferCGBitmapContextCompatibilityKey: true,
            kCVPixelBufferIOSurfacePropertiesKey: [:] as CFDictionary
        ]

        var pixelBufferOut: CVPixelBuffer?
        let createStatus = CVPixelBufferCreate(
            kCFAllocatorDefault,
            width,
            height,
            kCVPixelFormatType_32BGRA,
            attributes as CFDictionary,
            &pixelBufferOut
        )
        guard createStatus == kCVReturnSuccess, let pixelBuffer = pixelBufferOut else {
            return nil
        }

        CVPixelBufferLockBaseAddress(pixelBuffer, [])
        defer { CVPixelBufferUnlockBaseAddress(pixelBuffer, []) }

        guard let baseAddress = CVPixelBufferGetBaseAddress(pixelBuffer) else {
            return nil
        }

        let bytesPerRow = CVPixelBufferGetBytesPerRow(pixelBuffer)
        let colorSpace = CGColorSpaceCreateDeviceRGB()
        let bitmapInfo = CGBitmapInfo.byteOrder32Little.rawValue | CGImageAlphaInfo.premultipliedFirst.rawValue

        guard let context = CGContext(
            data: baseAddress,
            width: width,
            height: height,
            bitsPerComponent: 8,
            bytesPerRow: bytesPerRow,
            space: colorSpace,
            bitmapInfo: bitmapInfo
        ) else {
            return nil
        }

        context.draw(cgImage, in: CGRect(x: 0, y: 0, width: width, height: height))

        var formatDescriptionOut: CMVideoFormatDescription?
        let formatStatus = CMVideoFormatDescriptionCreateForImageBuffer(
            allocator: kCFAllocatorDefault,
            imageBuffer: pixelBuffer,
            formatDescriptionOut: &formatDescriptionOut
        )
        guard formatStatus == noErr, let formatDescription = formatDescriptionOut else {
            return nil
        }

        var timing = CMSampleTimingInfo(
            duration: CMTime(value: 1, timescale: 30),
            presentationTimeStamp: presentationTime,
            decodeTimeStamp: .invalid
        )

        var sampleBufferOut: CMSampleBuffer?
        let sampleStatus = CMSampleBufferCreateForImageBuffer(
            allocator: kCFAllocatorDefault,
            imageBuffer: pixelBuffer,
            dataReady: true,
            makeDataReadyCallback: nil,
            refcon: nil,
            formatDescription: formatDescription,
            sampleTiming: &timing,
            sampleBufferOut: &sampleBufferOut
        )
        guard sampleStatus == noErr, let sampleBuffer = sampleBufferOut else {
            return nil
        }

        if let attachments = CMSampleBufferGetSampleAttachmentsArray(sampleBuffer, createIfNecessary: true),
           CFArrayGetCount(attachments) > 0,
           let rawDict = CFArrayGetValueAtIndex(attachments, 0) {
            let dict = unsafeBitCast(rawDict, to: CFMutableDictionary.self)
            let key = Unmanaged.passUnretained(kCMSampleAttachmentKey_DisplayImmediately).toOpaque()
            let value = Unmanaged.passUnretained(kCFBooleanTrue).toOpaque()
            CFDictionarySetValue(dict, key, value)
        }

        return (sampleBuffer, CGSize(width: width, height: height))
    }
}

// MARK: - In-Memory Silent WAV Generator (Zero-Click 16-bit PCM)

enum SilentAudioFactory {
    /// Produces a 1-second 8kHz mono 16-bit signed PCM silent WAV in memory (~16 KB).
    static func makeSilentWAVData() -> Data {
        let sampleRate: UInt32 = 8_000
        let channels: UInt16 = 1
        let bitsPerSample: UInt16 = 16
        let byteRate: UInt32 = sampleRate * UInt32(channels) * UInt32(bitsPerSample / 8)
        let blockAlign: UInt16 = channels * (bitsPerSample / 8)
        let dataSize: UInt32 = byteRate // 1 second of all-zero 16-bit PCM samples
        let chunkSize: UInt32 = 36 + dataSize

        var data = Data(capacity: Int(44 + dataSize))
        data.append(contentsOf: "RIFF".utf8)
        data.appendLittleEndian(chunkSize)
        data.append(contentsOf: "WAVE".utf8)
        data.append(contentsOf: "fmt ".utf8)
        data.appendLittleEndian(UInt32(16))      // PCM subchunk size
        data.appendLittleEndian(UInt16(1))       // AudioFormat = PCM
        data.appendLittleEndian(channels)
        data.appendLittleEndian(sampleRate)
        data.appendLittleEndian(byteRate)
        data.appendLittleEndian(blockAlign)
        data.appendLittleEndian(bitsPerSample)
        data.append(contentsOf: "data".utf8)
        data.appendLittleEndian(dataSize)
        data.append(Data(count: Int(dataSize)))
        return data
    }
}

private extension Data {
    mutating func appendLittleEndian<T: FixedWidthInteger>(_ value: T) {
        var le = value.littleEndian
        Swift.withUnsafeBytes(of: &le) { bytes in
            append(contentsOf: bytes)
        }
    }
}

// MARK: - System-Wide Picture-in-Picture Floating Window Manager

@Observable
@MainActor
final class FloatingWindowManager: NSObject {
    // MARK: - Observable UI State
    let isSupported: Bool = AVPictureInPictureController.isPictureInPictureSupported()
    private(set) var isActive: Bool = false
    private(set) var isStarting: Bool = false
    private(set) var activeMode: FloatingOverlayMode?
    private(set) var activeColorScheme: ColorScheme
    private(set) var lastErrorMessage: String?

    var selectedGlobalMetrics: [FloatingMetricItem] {
        didSet {
            let sanitized = selectedGlobalMetrics.isEmpty
                ? FloatingMetricItem.defaultSelection
                : FloatingMetricItem.allCases.filter { selectedGlobalMetrics.contains($0) }
            if sanitized != selectedGlobalMetrics {
                selectedGlobalMetrics = sanitized
                return
            }
            store.saveFloatingMetrics(sanitized)
            if isActive, activeMode == .global, let engine = boundEngine {
                renderFrame(from: engine, forceFlush: true)
            }
        }
    }

    // MARK: - Non-Observed AVKit / Audio Internals
    @ObservationIgnored let displayLayer = AVSampleBufferDisplayLayer()
    @ObservationIgnored nonisolated(unsafe) let renderSynchronizer = AVSampleBufferRenderSynchronizer()
    @ObservationIgnored private let store: SharedSnapshotStore
    @ObservationIgnored private var pipController: AVPictureInPictureController?
    @ObservationIgnored nonisolated(unsafe) private var possibleObservation: NSKeyValueObservation?
    @ObservationIgnored nonisolated(unsafe) private var pendingStartTask: Task<Void, Never>?
    @ObservationIgnored private var silentPlayer: AVAudioPlayer?
    @ObservationIgnored private var lastPixelSize: CGSize = .zero
    @ObservationIgnored private weak var boundEngine: SystemTelemetryEngine?
    @ObservationIgnored var onDidStop: (() -> Void)?

    init(store: SharedSnapshotStore = .shared) {
        self.store = store
        self.selectedGlobalMetrics = store.loadFloatingMetrics()
        self.activeColorScheme = Self.currentSystemColorScheme()
        super.init()
        displayLayer.videoGravity = .resizeAspect
        displayLayer.preventsDisplaySleepDuringVideoPlayback = false
        renderSynchronizer.addRenderer(displayLayer.sampleBufferRenderer)
        renderSynchronizer.setRate(1.0, time: .zero)
    }

    deinit {
        pendingStartTask?.cancel()
        possibleObservation?.invalidate()
    }

    /// Runtime-guarded KVC style (`1`) hides the center play/pause button, skip controls, and bottom progress bar
    /// while preserving standard tap-to-reveal behavior (never auto-closing on tap) and keeping top Close (×) & Restore buttons.
    static func applyMinimalPlaybackControlsStyle(to controller: AVPictureInPictureController) {
        let setter = NSSelectorFromString("setControlsStyle:")
        guard controller.responds(to: setter) else { return }
        controller.setValue(1, forKey: "controlsStyle")
    }

    // MARK: - System Appearance Sync

    func updateColorScheme(_ scheme: ColorScheme) {
        guard activeColorScheme != scheme else { return }
        activeColorScheme = scheme
        if isActive || isStarting, let engine = boundEngine {
            renderFrame(from: engine, forceFlush: false)
        }
    }

    func updateInterfaceStyle(_ style: UIUserInterfaceStyle) {
        switch style {
        case .dark:
            updateColorScheme(.dark)
        case .light:
            updateColorScheme(.light)
        default:
            break
        }
    }

    private static func currentSystemColorScheme() -> ColorScheme {
        if let scene = UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene }).first {
            return scene.traitCollection.userInterfaceStyle == .dark ? .dark : .light
        }
        return UITraitCollection.current.userInterfaceStyle == .dark ? .dark : .light
    }

    // MARK: - Host Layer Attachment & Pre-Warm

    func prepareHostLayerIfNeeded(engine: SystemTelemetryEngine) {
        boundEngine = engine
        guard isSupported else { return }

        if pipController == nil {
            let contentSource = AVPictureInPictureController.ContentSource(
                sampleBufferDisplayLayer: displayLayer,
                playbackDelegate: self
            )
            let controller = AVPictureInPictureController(contentSource: contentSource)
            controller.delegate = self
            controller.requiresLinearPlayback = true
            controller.canStartPictureInPictureAutomaticallyFromInline = false
            Self.applyMinimalPlaybackControlsStyle(to: controller)
            self.pipController = controller

            possibleObservation = controller.observe(\.isPictureInPicturePossible, options: [.new]) { [weak self] _, change in
                guard change.newValue == true else { return }
                Task { @MainActor [weak self] in
                    self?.startPiPIfPending()
                }
            }
        }

        // Pre-enqueue one lightweight frame (without touching audio session) so PiP becomes possible immediately.
        let snapshot = FloatingOverlaySnapshot(
            mode: activeMode ?? .global,
            selectedGlobalMetrics: selectedGlobalMetrics,
            colorScheme: activeColorScheme,
            engine: engine
        )
        enqueueSnapshot(snapshot, forceFlush: true)
        pipController?.invalidatePlaybackState()
    }

    // MARK: - Public Controls

    func isModeActive(_ mode: FloatingOverlayMode) -> Bool {
        (isActive || isStarting) && activeMode == mode
    }

    func toggleMetric(_ item: FloatingMetricItem) {
        var current = selectedGlobalMetrics
        if current.contains(item) {
            guard current.count > 1 else { return } // Always keep at least 1 metric selected
            current.removeAll { $0 == item }
        } else {
            current.append(item)
        }
        selectedGlobalMetrics = FloatingMetricItem.allCases.filter { current.contains($0) }
    }

    func toggle(mode: FloatingOverlayMode, engine: SystemTelemetryEngine) {
        boundEngine = engine
        lastErrorMessage = nil

        guard isSupported else {
            lastErrorMessage = L10n.tr("floating.error.unsupported", fallback: "Picture in Picture is not supported on this device.")
            return
        }

        // Tapping the currently active mode closes the floating window.
        if (isActive || isStarting) && activeMode == mode {
            stop()
            return
        }

        // If PiP is already open in another mode, switch content seamlessly in place (identical window size).
        if isActive {
            activeMode = mode
            renderFrame(from: engine, forceFlush: false)
            return
        }

        start(mode: mode, engine: engine)
    }

    func start(mode: FloatingOverlayMode, engine: SystemTelemetryEngine) {
        boundEngine = engine
        lastErrorMessage = nil
        activeColorScheme = Self.currentSystemColorScheme()
        prepareHostLayerIfNeeded(engine: engine)

        guard let controller = pipController else {
            lastErrorMessage = L10n.tr("floating.error.unavailable", fallback: "Floating window controller is not ready yet. Please try again.")
            return
        }

        pendingStartTask?.cancel()
        activeMode = mode
        isStarting = true

        // Reset finite timeline to zero for standard (non-livestream) PiP presentation and enforce minimal controls.
        renderSynchronizer.setRate(1.0, time: .zero)
        Self.applyMinimalPlaybackControlsStyle(to: controller)

        activateAudioKeepAlive()
        renderFrame(from: engine, forceFlush: true)
        controller.invalidatePlaybackState()

        if controller.isPictureInPicturePossible {
            pendingStartTask = Task { @MainActor [weak self] in
                try? await Task.sleep(nanoseconds: 60_000_000)
                guard !Task.isCancelled else { return }
                self?.startPiPIfPending()
            }
        } else {
            pendingStartTask = Task { @MainActor [weak self] in
                for _ in 0..<12 {
                    try? await Task.sleep(nanoseconds: 200_000_000)
                    guard !Task.isCancelled, let self else { return }
                    guard self.isStarting, !self.isActive else { return }
                    self.renderFrame(from: engine, forceFlush: false)
                    self.pipController?.invalidatePlaybackState()
                    if self.pipController?.isPictureInPicturePossible == true {
                        self.startPiPIfPending()
                        return
                    }
                }
                guard let self, self.isStarting, !self.isActive else { return }
                self.isStarting = false
                self.activeMode = nil
                self.deactivateAudioKeepAlive()
                self.lastErrorMessage = L10n.tr(
                    "floating.error.pip_disabled",
                    fallback: "Unable to start floating window. Check Settings > General > Picture in Picture."
                )
            }
        }
    }

    func stop() {
        pendingStartTask?.cancel()
        pendingStartTask = nil

        if let controller = pipController, controller.isPictureInPictureActive {
            controller.stopPictureInPicture()
        } else {
            isStarting = false
            isActive = false
            activeMode = nil
            deactivateAudioKeepAlive()
            onDidStop?()
        }
    }

    func renderFrame(from engine: SystemTelemetryEngine, forceFlush: Bool = false) {
        boundEngine = engine
        guard isActive || isStarting else { return }
        // Refresh live system appearance on every frame in case appearance changed while backgrounded.
        let liveScheme = Self.currentSystemColorScheme()
        if liveScheme != activeColorScheme {
            activeColorScheme = liveScheme
        }

        let mode = activeMode ?? .global
        let snapshot = FloatingOverlaySnapshot(
            mode: mode,
            selectedGlobalMetrics: selectedGlobalMetrics,
            colorScheme: activeColorScheme,
            engine: engine
        )
        enqueueSnapshot(snapshot, forceFlush: forceFlush)
    }

    // MARK: - Finite Playback Time Range (Normal Non-Livestream PiP Style)

    nonisolated func currentFinitePlaybackTimeRange() -> CMTimeRange {
        let currentSeconds = max(0, CMTimeGetSeconds(renderSynchronizer.currentTime()))
        let safeSeconds = currentSeconds.isFinite ? currentSeconds : 0
        let finiteDuration = max(86_400.0, safeSeconds + 86_400.0)
        return CMTimeRange(
            start: .zero,
            duration: CMTime(seconds: finiteDuration, preferredTimescale: 600)
        )
    }

    // MARK: - Private Helpers

    private func startPiPIfPending() {
        guard isStarting, !isActive, let controller = pipController else { return }
        guard controller.isPictureInPicturePossible else { return }
        Self.applyMinimalPlaybackControlsStyle(to: controller)
        controller.startPictureInPicture()
    }

    private func enqueueSnapshot(_ snapshot: FloatingOverlaySnapshot, forceFlush: Bool) {
        let pts = renderSynchronizer.currentTime()
        guard let result = FloatingSampleBufferConverter.makeSampleBuffer(
            from: snapshot,
            presentationTime: pts
        ) else {
            return
        }

        let renderer = displayLayer.sampleBufferRenderer
        let sizeChanged = result.pixelSize != lastPixelSize
        if forceFlush || sizeChanged || renderer.status == .failed {
            renderer.flush()
            lastPixelSize = result.pixelSize
        }

        if renderer.isReadyForMoreMediaData {
            renderer.enqueue(result.buffer)
        } else {
            renderer.flush()
            renderer.enqueue(result.buffer)
        }
    }

    private func activateAudioKeepAlive() {
        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playback, mode: .moviePlayback, options: [.mixWithOthers])
            try session.setActive(true)
        } catch {
            // Continue gracefully; PiP may still run while foregrounded.
        }

        if silentPlayer == nil {
            let wavData = SilentAudioFactory.makeSilentWAVData()
            if let player = try? AVAudioPlayer(data: wavData) {
                player.numberOfLoops = -1
                player.volume = 0.0
                player.prepareToPlay()
                silentPlayer = player
            }
        }
        if silentPlayer?.isPlaying == false {
            silentPlayer?.play()
        }
    }

    private func deactivateAudioKeepAlive() {
        silentPlayer?.stop()
        silentPlayer?.currentTime = 0
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }
}

// MARK: - AVPictureInPictureControllerDelegate

extension FloatingWindowManager: AVPictureInPictureControllerDelegate {
    nonisolated func pictureInPictureControllerWillStartPictureInPicture(
        _ pictureInPictureController: AVPictureInPictureController
    ) {
        Task { @MainActor [weak self] in
            guard let self else { return }
            self.isStarting = true
            if let engine = self.boundEngine {
                self.renderFrame(from: engine, forceFlush: true)
            }
        }
    }

    nonisolated func pictureInPictureControllerDidStartPictureInPicture(
        _ pictureInPictureController: AVPictureInPictureController
    ) {
        Task { @MainActor [weak self] in
            guard let self else { return }
            self.pendingStartTask?.cancel()
            self.pendingStartTask = nil
            self.isStarting = false
            self.isActive = true
            self.lastErrorMessage = nil
            if let engine = self.boundEngine {
                self.renderFrame(from: engine, forceFlush: true)
            }
        }
    }

    nonisolated func pictureInPictureController(
        _ pictureInPictureController: AVPictureInPictureController,
        failedToStartPictureInPictureWithError error: any Error
    ) {
        let message = error.localizedDescription
        Task { @MainActor [weak self] in
            guard let self else { return }
            self.pendingStartTask?.cancel()
            self.pendingStartTask = nil
            self.isStarting = false
            self.isActive = false
            self.activeMode = nil
            self.lastErrorMessage = message
            self.deactivateAudioKeepAlive()
            self.onDidStop?()
        }
    }

    nonisolated func pictureInPictureControllerDidStopPictureInPicture(
        _ pictureInPictureController: AVPictureInPictureController
    ) {
        Task { @MainActor [weak self] in
            guard let self else { return }
            self.pendingStartTask?.cancel()
            self.pendingStartTask = nil
            self.isStarting = false
            self.isActive = false
            self.activeMode = nil
            self.deactivateAudioKeepAlive()
            self.onDidStop?()
        }
    }

    nonisolated func pictureInPictureController(
        _ pictureInPictureController: AVPictureInPictureController,
        restoreUserInterfaceForPictureInPictureStopWithCompletionHandler completionHandler: @escaping (Bool) -> Void
    ) {
        completionHandler(true)
    }
}

// MARK: - AVPictureInPictureSampleBufferPlaybackDelegate

extension FloatingWindowManager: AVPictureInPictureSampleBufferPlaybackDelegate {
    nonisolated func pictureInPictureController(
        _ pictureInPictureController: AVPictureInPictureController,
        setPlaying playing: Bool
    ) {
        // Keep telemetry stream updating smoothly in normal PiP mode.
        Task { @MainActor [weak self] in
            self?.renderSynchronizer.setRate(1.0, time: self?.renderSynchronizer.currentTime() ?? .zero)
            self?.pipController?.invalidatePlaybackState()
        }
    }

    nonisolated func pictureInPictureControllerTimeRangeForPlayback(
        _ pictureInPictureController: AVPictureInPictureController
    ) -> CMTimeRange {
        // Finite range suppresses iOS's "LIVE" livestream PiP badge & uses normal PiP presentation.
        currentFinitePlaybackTimeRange()
    }

    nonisolated func pictureInPictureControllerIsPlaybackPaused(
        _ pictureInPictureController: AVPictureInPictureController
    ) -> Bool {
        false
    }

    nonisolated func pictureInPictureController(
        _ pictureInPictureController: AVPictureInPictureController,
        didTransitionToRenderSize newRenderSize: CMVideoDimensions
    ) {
        // Aspect ratio stays fixed via unified canvas dimensions across all modes.
    }

    nonisolated func pictureInPictureController(
        _ pictureInPictureController: AVPictureInPictureController,
        skipByInterval skipInterval: CMTime,
        completion completionHandler: @escaping () -> Void
    ) {
        completionHandler()
    }
}
