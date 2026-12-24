import AVFoundation
import AVKit
import AudioToolbox
import CoreMotion
import Flutter
import UIKit
#if canImport(MediaPipeTasksVision)
import MediaPipeTasksVision
#endif

final class CameraPreviewView: UIView {
  override class var layerClass: AnyClass { AVCaptureVideoPreviewLayer.self }

  var previewLayer: AVCaptureVideoPreviewLayer {
    return layer as! AVCaptureVideoPreviewLayer
  }
}

final class CameraPreviewFactory: NSObject, FlutterPlatformViewFactory {
  private weak var bridge: CameraSensorBridge?

  init(bridge: CameraSensorBridge) {
    self.bridge = bridge
    super.init()
  }

  func createArgsCodec() -> FlutterMessageCodec & NSObjectProtocol {
    return FlutterStandardMessageCodec.sharedInstance()
  }

  func create(withFrame frame: CGRect, viewIdentifier viewId: Int64, arguments args: Any?) -> FlutterPlatformView {
    return CameraPlatformView(frame: frame, bridge: bridge)
  }
}

final class CameraPlatformView: NSObject, FlutterPlatformView {
  private let previewView: CameraPreviewView

  init(frame: CGRect, bridge: CameraSensorBridge?) {
    self.previewView = CameraPreviewView(frame: frame)
    super.init()
    self.previewView.backgroundColor = .black
    self.previewView.autoresizingMask = [.flexibleWidth, .flexibleHeight]
    self.previewView.previewLayer.videoGravity = .resizeAspect
    bridge?.attachPreviewLayer(self.previewView.previewLayer)
  }

  func view() -> UIView {
    return previewView
  }
}

final class OrientationStreamHandler: NSObject, FlutterStreamHandler {
  private weak var bridge: CameraSensorBridge?

  init(bridge: CameraSensorBridge) {
    self.bridge = bridge
    super.init()
  }

  func onListen(withArguments arguments: Any?, eventSink events: @escaping FlutterEventSink) -> FlutterError? {
    bridge?.setOrientationSink(events)
    return nil
  }

  func onCancel(withArguments arguments: Any?) -> FlutterError? {
    bridge?.setOrientationSink(nil)
    return nil
  }
}

final class PerceptionStreamHandler: NSObject, FlutterStreamHandler {
  private weak var bridge: CameraSensorBridge?

  init(bridge: CameraSensorBridge) {
    self.bridge = bridge
    super.init()
  }

  func onListen(withArguments arguments: Any?, eventSink events: @escaping FlutterEventSink) -> FlutterError? {
    bridge?.setPerceptionSink(events)
    return nil
  }

  func onCancel(withArguments arguments: Any?) -> FlutterError? {
    bridge?.setPerceptionSink(nil)
    return nil
  }
}

final class CameraSensorBridge: NSObject, AVCaptureFileOutputRecordingDelegate, AVCaptureVideoDataOutputSampleBufferDelegate {
  private let session = AVCaptureSession()
  private let sessionQueue = DispatchQueue(label: "kamerakita.camera.session")
  private let videoDataQueue = DispatchQueue(label: "kamerakita.camera.analysis")
  private let imuQueue = OperationQueue()
  private let motionManager = CMMotionManager()
  private var movieOutput = AVCaptureMovieFileOutput()
  private var videoDataOutput = AVCaptureVideoDataOutput()
  private weak var previewLayer: AVCaptureVideoPreviewLayer?

  private var orientationSink: FlutterEventSink?
  private var perceptionSink: FlutterEventSink?
  private var currentOrientation = "PORTRAIT"

  private var wideDevice: AVCaptureDevice?
  private var ultraWideDevice: AVCaptureDevice?
  private var activeDevice: AVCaptureDevice?
  private var isUsingWide = false
  private var hasWideLens = false
  private var wideLabel = "0.5x"

  private var isRecording = false
  private var currentSessionId: String?
  private var currentSessionDir: URL?
  private var pendingStopResult: FlutterResult?
  private var lastFinalization: (data: [String: Any]?, error: String?)?

  private var imuFileHandle: FileHandle?
  private var accelSamples = 0
  private var gyroSamples = 0
  private var lastAccelNs: Int64 = 0
  private var lastGyroNs: Int64 = 0
  private var imuBootOffsetNs: Double = 0

  private var handTrackingAvailable = false
  private var lastAnalyzedMs: CFTimeInterval = 0
  private var lastReportedHands = -1
  #if canImport(MediaPipeTasksVision)
  private var handLandmarker: HandLandmarker?
  #endif

  private var recordingsRoot: URL {
    let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first!
    let dir = docs.appendingPathComponent("recordings", isDirectory: true)
    try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    return dir
  }

  func register(with registry: FlutterPluginRegistry) {
    guard let registrar = registry.registrar(forPlugin: "CameraSensorBridge") else { return }
    let messenger = registrar.messenger()

    registrar.register(CameraPreviewFactory(bridge: self), withId: "kamerakita/preview")

    let methodChannel = FlutterMethodChannel(name: "kamerakita.ai/camera_sensor", binaryMessenger: messenger)
    methodChannel.setMethodCallHandler { [weak self] call, result in
      self?.handleMethodCall(call, result: result)
    }

    let orientationChannel = FlutterEventChannel(name: "kamerakita.ai/orientation", binaryMessenger: messenger)
    orientationChannel.setStreamHandler(OrientationStreamHandler(bridge: self))

    let perceptionChannel = FlutterEventChannel(name: "kamerakita.ai/perception", binaryMessenger: messenger)
    perceptionChannel.setStreamHandler(PerceptionStreamHandler(bridge: self))

    setupOrientationObserver()
    setupHandLandmarker(registrar: registrar)
  }

  private func setupHandLandmarker(registrar: FlutterPluginRegistrar) {
    #if canImport(MediaPipeTasksVision)
    let key = registrar.lookupKey(forAsset: "assets/hand_landmarker.task")
    guard let modelPath = Bundle.main.path(forResource: key, ofType: nil) else {
      handTrackingAvailable = false
      return
    }
    let options = HandLandmarkerOptions()
    options.baseOptions.modelAssetPath = modelPath
    options.runningMode = .video
    options.numHands = 2
    do {
      handLandmarker = try HandLandmarker(options: options)
      handTrackingAvailable = true
    } catch {
      handTrackingAvailable = false
    }
    #else
    handTrackingAvailable = false
    #endif
  }

  private func setupOrientationObserver() {
    UIDevice.current.beginGeneratingDeviceOrientationNotifications()
    NotificationCenter.default.addObserver(
      self,
      selector: #selector(handleOrientationChange),
      name: UIDevice.orientationDidChangeNotification,
      object: nil
    )
    updateOrientationState()
  }

  @objc private func handleOrientationChange() {
    updateOrientationState()
  }

  private func updateOrientationState() {
    let orientation = UIDevice.current.orientation
    var mapped: String?
    switch orientation {
    case .landscapeLeft:
      mapped = "LANDSCAPE_LEFT"
    case .landscapeRight:
      mapped = "LANDSCAPE_RIGHT"
    case .portrait, .portraitUpsideDown:
      mapped = "PORTRAIT"
    default:
      if let iface = UIApplication.shared.connectedScenes
        .compactMap({ $0 as? UIWindowScene })
        .first?.interfaceOrientation {
        switch iface {
        case .landscapeRight:
          mapped = "LANDSCAPE_LEFT"
        case .landscapeLeft:
          mapped = "LANDSCAPE_RIGHT"
        default:
          mapped = "PORTRAIT"
        }
      }
    }
    guard let nextOrientation = mapped else { return }
    if nextOrientation != currentOrientation {
      currentOrientation = nextOrientation
      DispatchQueue.main.async { [weak self] in
        guard let self = self else { return }
        self.orientationSink?(nextOrientation)
        self.syncPreviewConnectionOrientation()
      }
    }
  }

  func setOrientationSink(_ sink: FlutterEventSink?) {
    orientationSink = sink
    sink?(currentOrientation)
  }

  func setPerceptionSink(_ sink: FlutterEventSink?) {
    perceptionSink = sink
    if lastReportedHands >= 0 {
      sink?(["hands": lastReportedHands])
    }
  }

  func attachPreviewLayer(_ layer: AVCaptureVideoPreviewLayer) {
    DispatchQueue.main.async { [weak self] in
      guard let self = self else { return }
      self.previewLayer = layer
      layer.session = self.session
      self.syncPreviewConnectionOrientation()
    }
  }

  private func currentVideoOrientation() -> AVCaptureVideoOrientation {
    switch currentOrientation {
    case "LANDSCAPE_LEFT":
      return .landscapeRight
    case "LANDSCAPE_RIGHT":
      return .landscapeLeft
    default:
      return .portrait
    }
  }

  private func syncPreviewConnectionOrientation() {
    if let conn = previewLayer?.connection, conn.isVideoOrientationSupported {
      conn.videoOrientation = currentVideoOrientation()
    }
  }

  private func handleMethodCall(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    switch call.method {
    case "startCamera":
      startCamera(result: result)
    case "stopPreview":
      sessionQueue.async { [weak self] in
        guard let self = self else { return }
        if !self.isRecording && self.session.isRunning {
          self.session.stopRunning()
        }
      }
      DispatchQueue.main.async {
        UIApplication.shared.isIdleTimerDisabled = false
      }
      result(nil)
    case "switchLens":
      let args = call.arguments as? [String: Any]
      let wide = (args?["wide"] as? Bool) ?? true
      switchLens(wide: wide, result: result)
    case "imuStatus":
      result(imuStatusPayload())
    case "orientation":
      result(currentOrientation)
    case "playCue":
      let args = call.arguments as? [String: Any]
      let type = (args?["type"] as? String) ?? "tick"
      playCue(type)
      result(nil)
    case "startRecording":
      let args = call.arguments as? [String: Any]
      let metadata = (args?["metadata"] as? [String: Any]) ?? [:]
      startRecording(metadata: metadata, result: result)
    case "stopRecording":
      stopRecording(result: result)
    case "history":
      result(loadHistory())
    case "inspect":
      let args = call.arguments as? [String: Any]
      guard let id = args?["id"] as? String else {
        result(FlutterError(code: "INVALID", message: "Missing clip id", details: nil))
        return
      }
      inspectClip(id: id, result: result)
    case "play":
      let args = call.arguments as? [String: Any]
      guard let id = args?["id"] as? String else {
        result(FlutterError(code: "INVALID", message: "Missing clip id", details: nil))
        return
      }
      playClip(id: id, result: result)
    case "prepareUploadFiles":
      let args = call.arguments as? [String: Any]
      guard let id = args?["id"] as? String else {
        result(FlutterError(code: "INVALID", message: "Missing clip id", details: nil))
        return
      }
      let dir = recordingsRoot.appendingPathComponent(id, isDirectory: true)
      result([
        "video_path": dir.appendingPathComponent("video.mp4").path,
        "imu_path": dir.appendingPathComponent("imu.csv").path,
      ])
    case "cleanupUploadFiles":
      result(nil)
    case "openPilot":
      if let urlStr = call.arguments as? String, let url = URL(string: urlStr) {
        DispatchQueue.main.async {
          UIApplication.shared.open(url)
        }
      }
      result(nil)
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  private func playCue(_ type: String) {
    switch type {
    case "start":
      AudioServicesPlaySystemSound(1117)
    case "stop":
      AudioServicesPlaySystemSound(1118)
    case "hand_warn":
      AudioServicesPlaySystemSound(1053)
    case "error":
      AudioServicesPlaySystemSound(1073)
    default:
      AudioServicesPlaySystemSound(1104)
    }
  }

  private func capabilitiesPayload() -> [String: Any] {
    return [
      "has_wide": hasWideLens,
      "wide_mode": hasWideLens ? "physical" : "none",
      "wide_label": wideLabel,
      "min_zoom": hasWideLens ? 0.5 : 1.0,
      "max_zoom": Double(activeDevice?.maxAvailableVideoZoomFactor ?? 1.0),
      "current_zoom": isUsingWide ? 0.5 : 1.0,
      "is_wide": isUsingWide,
      "hand_tracking_available": handTrackingAvailable,
    ]
  }

  private func startCamera(result: @escaping FlutterResult) {
    AVCaptureDevice.requestAccess(for: .video) { [weak self] videoGranted in
      guard videoGranted else {
        result(FlutterError(code: "PERMISSION", message: "Izin kamera diperlukan.", details: nil))
        return
      }
      AVCaptureDevice.requestAccess(for: .audio) { [weak self] _ in
        guard let self = self else { return }
        self.sessionQueue.async {
          self.configureSession(preferWide: true) { err in
            DispatchQueue.main.async {
              if let err = err {
                result(FlutterError(code: "CAMERA", message: err.localizedDescription, details: nil))
              } else {
                UIApplication.shared.isIdleTimerDisabled = true
                result(self.capabilitiesPayload())
              }
            }
          }
        }
      }
    }
  }

  private func configureSession(preferWide: Bool, completion: @escaping (Error?) -> Void) {
    session.beginConfiguration()
    session.sessionPreset = .hd1920x1080

    for input in session.inputs {
      session.removeInput(input)
    }
    for output in session.outputs {
      session.removeOutput(output)
    }

    ultraWideDevice = AVCaptureDevice.default(.builtInUltraWideCamera, for: .video, position: .back)
    wideDevice = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .back)
    hasWideLens = ultraWideDevice != nil

    let chosen: AVCaptureDevice?
    if preferWide, let ultra = ultraWideDevice {
      chosen = ultra
      isUsingWide = true
    } else {
      chosen = wideDevice ?? ultraWideDevice
      isUsingWide = (chosen == ultraWideDevice && ultraWideDevice != nil)
    }
    activeDevice = chosen

    guard let videoDevice = chosen else {
      session.commitConfiguration()
      completion(NSError(domain: "KameraKita", code: -1, userInfo: [NSLocalizedDescriptionKey: "Kamera belakang tidak ditemukan."]))
      return
    }

    do {
      let videoInput = try AVCaptureDeviceInput(device: videoDevice)
      if session.canAddInput(videoInput) {
        session.addInput(videoInput)
      }
      try videoDevice.lockForConfiguration()
      let fps30 = CMTime(value: 1, timescale: 30)
      if videoDevice.activeFormat.videoSupportedFrameRateRanges.contains(where: { $0.maxFrameRate >= 30 }) {
        videoDevice.activeVideoMinFrameDuration = fps30
        videoDevice.activeVideoMaxFrameDuration = fps30
      }
      videoDevice.unlockForConfiguration()

      if let audioDevice = AVCaptureDevice.default(for: .audio),
         let audioInput = try? AVCaptureDeviceInput(device: audioDevice),
         session.canAddInput(audioInput) {
        session.addInput(audioInput)
      }

      let newMovieOutput = AVCaptureMovieFileOutput()
      if session.canAddOutput(newMovieOutput) {
        session.addOutput(newMovieOutput)
        movieOutput = newMovieOutput
      }

      let newDataOutput = AVCaptureVideoDataOutput()
      newDataOutput.alwaysDiscardsLateVideoFrames = true
      newDataOutput.videoSettings = [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA]
      newDataOutput.setSampleBufferDelegate(self, queue: videoDataQueue)
      if session.canAddOutput(newDataOutput) {
        session.addOutput(newDataOutput)
        videoDataOutput = newDataOutput
      }

      session.commitConfiguration()
      if !session.isRunning {
        session.startRunning()
      }
      DispatchQueue.main.async { [weak self] in
        self?.syncPreviewConnectionOrientation()
      }
      completion(nil)
    } catch {
      session.commitConfiguration()
      completion(error)
    }
  }

  private func switchLens(wide: Bool, result: @escaping FlutterResult) {
    if isRecording {
      result(capabilitiesPayload())
      return
    }
    sessionQueue.async { [weak self] in
      guard let self = self else { return }
      self.configureSession(preferWide: wide) { err in
        DispatchQueue.main.async {
          if let err = err {
            result(FlutterError(code: "CAMERA", message: err.localizedDescription, details: nil))
          } else {
            result(self.capabilitiesPayload())
          }
        }
      }
    }
  }

  private func imuStatusPayload() -> [String: Any] {
    let nowNs = Int64(ProcessInfo.processInfo.systemUptime * 1_000_000_000)
    return [
      "accelerometer": motionManager.isAccelerometerAvailable,
      "gyroscope": motionManager.isGyroAvailable,
      "accel_samples": accelSamples,
      "gyro_samples": gyroSamples,
      "accel_live": isRecording && (nowNs - lastAccelNs < 2_000_000_000),
      "gyro_live": isRecording && (nowNs - lastGyroNs < 2_000_000_000),
    ]
  }

  private func startRecording(metadata: [String: Any], result: @escaping FlutterResult) {
    if currentOrientation != "LANDSCAPE_LEFT" && currentOrientation != "LANDSCAPE_RIGHT" {
      result(FlutterError(code: "ORIENTATION_INVALID", message: "Must record in landscape", details: nil))
      return
    }
    if isRecording {
      result(FlutterError(code: "BUSY", message: "Sesi masih aktif.", details: nil))
      return
    }

    let freeBytes = (try? recordingsRoot.resourceValues(forKeys: [.volumeAvailableCapacityForImportantUsageKey]).volumeAvailableCapacityForImportantUsage) ?? Int64.max
    if freeBytes < 300 * 1024 * 1024 {
      playCue("error")
      result(FlutterError(code: "STORAGE_LOW", message: "Penyimpanan iPhone hampir penuh (< 300 MB).", details: nil))
      return
    }

    let sessionId = UUID().uuidString.lowercased()
    let dir = recordingsRoot.appendingPathComponent(sessionId, isDirectory: true)
    do {
      try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
      var enriched = metadata
      enriched["device"] = "Apple \(UIDevice.current.model)"
      let metaData = try JSONSerialization.data(withJSONObject: enriched, options: [.prettyPrinted])
      try metaData.write(to: dir.appendingPathComponent("metadata.json"))

      let csvUrl = dir.appendingPathComponent("imu.csv")
      FileManager.default.createFile(atPath: csvUrl.path, contents: "timestamp,sensor,x,y,z\n".data(using: .utf8))
      imuFileHandle = try FileHandle(forWritingTo: csvUrl)
      imuFileHandle?.seekToEndOfFile()
    } catch {
      result(FlutterError(code: "START", message: error.localizedDescription, details: nil))
      return
    }

    isRecording = true
    currentSessionId = sessionId
    currentSessionDir = dir
    lastFinalization = nil
    accelSamples = 0
    gyroSamples = 0
    lastAccelNs = 0
    lastGyroNs = 0
    imuBootOffsetNs = Date().timeIntervalSince1970 * 1_000_000_000 - ProcessInfo.processInfo.systemUptime * 1_000_000_000

    DispatchQueue.main.async {
      UIApplication.shared.isIdleTimerDisabled = true
    }

    startImu()

    let partialUrl = dir.appendingPathComponent("recording.partial.mp4")
    sessionQueue.async { [weak self] in
      guard let self = self else { return }
      if let conn = self.movieOutput.connection(with: .video), conn.isVideoOrientationSupported {
        conn.videoOrientation = self.currentVideoOrientation()
      }
      self.movieOutput.startRecording(to: partialUrl, recordingDelegate: self)
      self.playCue("start")
      DispatchQueue.main.async {
        result(nil)
      }
    }
  }

  private func startImu() {
    imuQueue.maxConcurrentOperationCount = 1
    if motionManager.isAccelerometerAvailable {
      motionManager.accelerometerUpdateInterval = 0.01
      motionManager.startAccelerometerUpdates(to: imuQueue) { [weak self] data, _ in
        guard let self = self, self.isRecording, let d = data else { return }
        let ts = Int64(d.timestamp * 1_000_000_000)
        self.lastAccelNs = ts
        self.accelSamples += 1
        let line = "\(ts),ACCEL,\(d.acceleration.x * 9.80665),\(d.acceleration.y * 9.80665),\(d.acceleration.z * 9.80665)\n"
        if let bytes = line.data(using: .utf8) {
          self.imuFileHandle?.write(bytes)
        }
      }
    }
    if motionManager.isGyroAvailable {
      motionManager.gyroUpdateInterval = 0.01
      motionManager.startGyroUpdates(to: imuQueue) { [weak self] data, _ in
        guard let self = self, self.isRecording, let d = data else { return }
        let ts = Int64(d.timestamp * 1_000_000_000)
        self.lastGyroNs = ts
        self.gyroSamples += 1
        let line = "\(ts),GYRO,\(d.rotationRate.x),\(d.rotationRate.y),\(d.rotationRate.z)\n"
        if let bytes = line.data(using: .utf8) {
          self.imuFileHandle?.write(bytes)
        }
      }
    }
  }

  private func stopImu() {
    motionManager.stopAccelerometerUpdates()
    motionManager.stopGyroUpdates()
    try? imuFileHandle?.close()
    imuFileHandle = nil
  }

  private func stopRecording(result: @escaping FlutterResult) {
    if let finalized = lastFinalization {
      lastFinalization = nil
      if let err = finalized.error {
        result(FlutterError(code: "RECORDING", message: err, details: nil))
      } else {
        result(finalized.data)
      }
      return
    }
    if !isRecording || pendingStopResult != nil {
      result(FlutterError(code: "STATE", message: "Tidak ada sesi yang dapat dihentikan.", details: nil))
      return
    }
    pendingStopResult = result
    sessionQueue.async { [weak self] in
      self?.movieOutput.stopRecording()
    }
  }

  func fileOutput(_ output: AVCaptureFileOutput, didFinishRecordingTo outputFileURL: URL, from connections: [AVCaptureConnection], error: Error?) {
    isRecording = false
    stopImu()

    guard let dir = currentSessionDir, let sessionId = currentSessionId else {
      finishCapture(data: nil, error: error?.localizedDescription ?? "Sesi tidak ditemukan")
      return
    }

    if let error = error {
      finishCapture(data: nil, error: error.localizedDescription)
      return
    }

    let finalUrl = dir.appendingPathComponent("video.mp4")
    do {
      if FileManager.default.fileExists(atPath: finalUrl.path) {
        try FileManager.default.removeItem(at: finalUrl)
      }
      try FileManager.default.moveItem(at: outputFileURL, to: finalUrl)
      let specs = buildSpecs(url: finalUrl)
      let specsData = try JSONSerialization.data(withJSONObject: specs, options: [.prettyPrinted])
      try specsData.write(to: dir.appendingPathComponent("specs.json"))
      finishCapture(data: ["id": sessionId, "directory": dir.path], error: nil)
    } catch {
      finishCapture(data: nil, error: error.localizedDescription)
    }
  }

  private func finishCapture(data: [String: Any]?, error: String?) {
    playCue(error == nil ? "stop" : "error")
    DispatchQueue.main.async { [weak self] in
      guard let self = self else { return }
      if let pending = self.pendingStopResult {
        self.pendingStopResult = nil
        if let error = error {
          pending(FlutterError(code: "RECORDING", message: error, details: nil))
        } else {
          pending(data)
        }
      } else {
        self.lastFinalization = (data, error)
        if let error = error {
          self.perceptionSink?(["event": "recording_error", "message": error])
        }
      }
    }
  }

  func captureOutput(_ output: AVCaptureOutput, didOutput sampleBuffer: CMSampleBuffer, from connection: AVCaptureConnection) {
    #if canImport(MediaPipeTasksVision)
    guard let handLandmarker = handLandmarker else { return }
    let now = CACurrentMediaTime()
    if now - lastAnalyzedMs < 0.25 { return }
    lastAnalyzedMs = now

    guard let mpImage = try? MPImage(sampleBuffer: sampleBuffer) else { return }
    let tsMs = Int(now * 1000)
    if let res = try? handLandmarker.detect(videoFrame: mpImage, timestampInMilliseconds: tsMs) {
      let count = res.landmarks.count
      if count != lastReportedHands {
        lastReportedHands = count
        DispatchQueue.main.async { [weak self] in
          self?.perceptionSink?(["hands": count])
        }
      }
    }
    #endif
  }

  private func buildSpecs(url: URL) -> [String: Any] {
    let asset = AVURLAsset(url: url)
    let durationMs = Int(CMTimeGetSeconds(asset.duration) * 1000)
    let videoTrack = asset.tracks(withMediaType: .video).first
    let audioTracks = asset.tracks(withMediaType: .audio).count
    let size = videoTrack?.naturalSize.applying(videoTrack?.preferredTransform ?? .identity) ?? .zero
    let width = Int(abs(size.width))
    let height = Int(abs(size.height))
    let fps = Double(videoTrack?.nominalFrameRate ?? 30)
    let cfr = abs(fps - 30.0) < 0.5 || abs(fps - 60.0) < 0.5
    return [
      "audio_tracks": audioTracks,
      "width": width,
      "height": height,
      "rotation": 0,
      "fps": fps,
      "cfr": cfr,
      "frames": Int(fps * CMTimeGetSeconds(asset.duration)),
      "duration_ms": durationMs,
      "container": "video/mp4",
      "codec": "video/avc",
    ]
  }

  private func inspectClip(id: String, result: @escaping FlutterResult) {
    let dir = recordingsRoot.appendingPathComponent(id, isDirectory: true)
    let specsUrl = dir.appendingPathComponent("specs.json")
    if let data = try? Data(contentsOf: specsUrl),
       let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
      result(json)
      return
    }
    let videoUrl = dir.appendingPathComponent("video.mp4")
    guard FileManager.default.fileExists(atPath: videoUrl.path) else {
      result(FlutterError(code: "NOT_FOUND", message: "Video tidak ditemukan.", details: nil))
      return
    }
    result(buildSpecs(url: videoUrl))
  }

  private func playClip(id: String, result: @escaping FlutterResult) {
    let videoUrl = recordingsRoot.appendingPathComponent(id, isDirectory: true).appendingPathComponent("video.mp4")
    guard FileManager.default.fileExists(atPath: videoUrl.path) else {
      result(FlutterError(code: "NOT_FOUND", message: "Video tidak ditemukan.", details: nil))
      return
    }
    DispatchQueue.main.async {
      guard let root = UIApplication.shared.connectedScenes
        .compactMap({ $0 as? UIWindowScene })
        .flatMap({ $0.windows })
        .first(where: { $0.isKeyWindow })?.rootViewController else {
        result(FlutterError(code: "UI", message: "Tampilan tidak tersedia.", details: nil))
        return
      }
      let player = AVPlayer(url: videoUrl)
      let vc = AVPlayerViewController()
      vc.player = player
      root.present(vc, animated: true) {
        player.play()
      }
      result(nil)
    }
  }

  private func loadHistory() -> [[String: Any]] {
    guard let dirs = try? FileManager.default.contentsOfDirectory(
      at: recordingsRoot,
      includingPropertiesForKeys: [.creationDateKey],
      options: [.skipsHiddenFiles]
    ) else { return [] }

    var items: [[String: Any]] = []
    for dir in dirs {
      let videoUrl = dir.appendingPathComponent("video.mp4")
      guard FileManager.default.fileExists(atPath: videoUrl.path) else { continue }
      let attrs = try? FileManager.default.attributesOfItem(atPath: videoUrl.path)
      let created = (attrs?[.creationDate] as? Date) ?? Date()
      var taskName = "Rekaman"
      if let metaData = try? Data(contentsOf: dir.appendingPathComponent("metadata.json")),
         let meta = try? JSONSerialization.jsonObject(with: metaData) as? [String: Any],
         let name = meta["task_name"] as? String {
        taskName = name
      }
      var durationMs = 0
      if let specsData = try? Data(contentsOf: dir.appendingPathComponent("specs.json")),
         let specs = try? JSONSerialization.jsonObject(with: specsData) as? [String: Any],
         let dur = specs["duration_ms"] as? Int {
        durationMs = dur
      }
      var uploaded = false
      if let revData = try? Data(contentsOf: dir.appendingPathComponent("review.json")),
         let rev = try? JSONSerialization.jsonObject(with: revData) as? [String: Any],
         let up = rev["uploaded"] as? Bool {
        uploaded = up
      }
      items.append([
        "id": dir.lastPathComponent,
        "time": Int(created.timeIntervalSince1970 * 1000),
        "directory": dir.path,
        "task": taskName,
        "duration_ms": durationMs,
        "uploaded": uploaded,
      ])
    }
    return items.sorted { ($0["time"] as? Int ?? 0) > ($1["time"] as? Int ?? 0) }
  }
}
