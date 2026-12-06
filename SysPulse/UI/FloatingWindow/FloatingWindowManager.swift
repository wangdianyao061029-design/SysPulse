import Foundation
import SwiftUI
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

        let nowPTS = CMClockGetTime(CMClockGetHostTimeClock())
        var timing = CMSampleTimingInfo(
            duration: CMTime(value: 1, timescale: 30),
            presentationTimeStamp: nowPTS,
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
        super.init()
        displayLayer.videoGravity = .resizeAspect
        displayLayer.preventsDisplaySleepDuringVideoPlayback = false
    }

    deinit {
        pendingStartTask?.cancel()
        possibleObservation?.invalidate()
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

        // If PiP is already open in another mode, switch content seamlessly in place.
        if isActive {
            activeMode = mode
            renderFrame(from: engine, forceFlush: true)
            return
        }

        start(mode: mode, engine: engine)
    }

    func start(mode: FloatingOverlayMode, engine: SystemTelemetryEngine) {
        boundEngine = engine
        lastErrorMessage = nil
        prepareHostLayerIfNeeded(engine: engine)

        guard let controller = pipController else {
            lastErrorMessage = L10n.tr("floating.error.unavailable", fallback: "Floating window controller is not ready yet. Please try again.")
            return
        }

        pendingStartTask?.cancel()
        activeMode = mode
        isStarting = true

        activateAudioKeepAlive()
        renderFrame(from: engine, forceFlush: true)
        controller.invalidatePlaybackState()

        if controller.isPictureInPicturePossible {
            // Brief yield lets AVSampleBufferDisplayLayer commit the freshly enqueued frame.
            pendingStartTask = Task { @MainActor [weak self] in
                try? await Task.sleep(nanoseconds: 60_000_000)
                guard !Task.isCancelled else { return }
                self?.startPiPIfPending()
            }
        } else {
            // Wait for KVO isPictureInPicturePossible, with retry + timeout guard.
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
        let mode = activeMode ?? .global
        let snapshot = FloatingOverlaySnapshot(
            mode: mode,
            selectedGlobalMetrics: selectedGlobalMetrics,
            engine: engine
        )
        enqueueSnapshot(snapshot, forceFlush: forceFlush)
    }

    // MARK: - Private Helpers

    private func startPiPIfPending() {
        guard isStarting, !isActive, let controller = pipController else { return }
        guard controller.isPictureInPicturePossible else { return }
        controller.startPictureInPicture()
    }

    private func enqueueSnapshot(_ snapshot: FloatingOverlaySnapshot, forceFlush: Bool) {
        guard let result = FloatingSampleBufferConverter.makeSampleBuffer(from: snapshot) else {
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
            self?.isStarting = true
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
        // Keep telemetry stream live even if user taps the PiP play/pause overlay.
        Task { @MainActor [weak self] in
            self?.pipController?.invalidatePlaybackState()
        }
    }

    nonisolated func pictureInPictureControllerTimeRangeForPlayback(
        _ pictureInPictureController: AVPictureInPictureController
    ) -> CMTimeRange {
        CMTimeRange(start: .zero, duration: .positiveInfinity)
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
        // Aspect ratio is controlled cleanly by the enqueued sample buffer dimensions.
    }

    nonisolated func pictureInPictureController(
        _ pictureInPictureController: AVPictureInPictureController,
        skipByInterval skipInterval: CMTime,
        completion completionHandler: @escaping () -> Void
    ) {
        completionHandler()
    }
}
