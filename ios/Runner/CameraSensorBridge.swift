import AVFoundation
import AVKit
import AudioToolbox
import CoreMotion
import CryptoKit
import DeviceCheck
import Flutter
import Security
import UIKit
import Vision
import simd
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

final class CameraSensorBridge: NSObject, AVCaptureFileOutputRecordingDelegate, AVCaptureVideoDataOutputSampleBufferDelegate, AVSpeechSynthesizerDelegate {
  private let keychainService = "com.kamerakita.mobile.secure"
  private let signingKeyTag = "com.kamerakita.mobile.signing.ecdsa.p256"
  private let speechSynthesizer = AVSpeechSynthesizer()
  private var pendingSpeechResult: FlutterResult?
  private var countdownPlayer: AVAudioPlayer?
  private var countdownAudioUrl: URL?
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
  private var frameTsFileHandle: FileHandle?
  private var accelSamples = 0
  private var gyroSamples = 0
  private var lastAccelNs: Int64 = 0
  private var lastGyroNs: Int64 = 0
  private var imuFirstNs: Int64 = 0
  private var imuLastNs: Int64 = 0
  private var accelDeltaCount = 0
  private var accelDeltaMean: Double = 0
  private var accelDeltaM2: Double = 0
  private var sessionStartedAtNs: Int64 = 0

  // Per-frame video sync, intrinsics, mount & ownership binding
  private var currentMount = "head_mount"
  private var currentOwnerUserId: String? = nil
  private var currentOwnerEmailSha256: String? = nil
  private var videoFrameIndex = 0
  private var videoFirstPtsNs: Int64 = 0
  private var videoLastPtsNs: Int64 = 0
  private var intrinsicsCaptured = false
  private var capturedFx: Double? = nil
  private var capturedFy: Double? = nil
  private var capturedCx: Double? = nil
  private var capturedCy: Double? = nil
  private var capturedIntrinsicsSource = "avfoundation_fov_fallback"

  // Quality metrics (Hand ~4 FPS, Blur ~1 FPS, Face PII ~1 FPS)
  private var handFramesAnalyzed = 0
  private var handFramesDetected = 0
  private var lastQualitySampleSec: CFTimeInterval = 0
  private var blurScoreSum: Double = 0
  private var blurScoreCount = 0
  private var blurScoreMin: Double = Double.greatestFiniteMagnitude
  private var blurryFrameCount = 0
  private var faceFramesAnalyzed = 0
  private var faceFramesDetected = 0
  private var faceTimestampsMs: [Int] = []
  private lazy var faceDetectRequest = VNDetectFaceRectanglesRequest()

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
    speechSynthesizer.delegate = self
    let audioKey = registrar.lookupKey(forAsset: "assets/start_recording.mp3")
    if let path = Bundle.main.path(forResource: audioKey, ofType: nil) {
      countdownAudioUrl = URL(fileURLWithPath: path)
    } else {
      let direct = Bundle.main.bundleURL.appendingPathComponent(audioKey)
      if FileManager.default.fileExists(atPath: direct.path) {
        countdownAudioUrl = direct
      }
    }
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

  // MARK: - Keychain Secure Storage (Login Session & Contributor Profile)

  private func saveSecureData(key: String, value: String) -> Bool {
    guard let data = value.data(using: .utf8) else { return false }
    let query: [String: Any] = [
      kSecClass as String: kSecClassGenericPassword,
      kSecAttrService as String: keychainService,
      kSecAttrAccount as String: key,
    ]
    SecItemDelete(query as CFDictionary)
    var attributes = query
    attributes[kSecValueData as String] = data
    attributes[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
    return SecItemAdd(attributes as CFDictionary, nil) == errSecSuccess
  }

  private func readSecureData(key: String) -> String? {
    let query: [String: Any] = [
      kSecClass as String: kSecClassGenericPassword,
      kSecAttrService as String: keychainService,
      kSecAttrAccount as String: key,
      kSecReturnData as String: true,
      kSecMatchLimit as String: kSecMatchLimitOne,
    ]
    var item: CFTypeRef?
    let status = SecItemCopyMatching(query as CFDictionary, &item)
    guard status == errSecSuccess, let data = item as? Data else { return nil }
    return String(data: data, encoding: .utf8)
  }

  private func deleteSecureData(key: String) -> Bool {
    let query: [String: Any] = [
      kSecClass as String: kSecClassGenericPassword,
      kSecAttrService as String: keychainService,
      kSecAttrAccount as String: key,
    ]
    let status = SecItemDelete(query as CFDictionary)
    return status == errSecSuccess || status == errSecItemNotFound
  }

  // MARK: - MediaPipe Hand Landmarker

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

  // MARK: - Orientation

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
      // Head-mount often tilts >45° downward (.faceDown / .faceUp), where
      // UIDeviceOrientation cannot distinguish left vs right landscape.
      // Use live accelerometer gravity X-axis when available to avoid 180° upside-down recordings.
      if let acc = motionManager.accelerometerData?.acceleration {
        if abs(acc.x) >= 0.2 && abs(acc.x) >= abs(acc.y) {
          mapped = acc.x < 0 ? "LANDSCAPE_LEFT" : "LANDSCAPE_RIGHT"
        }
      }
      if mapped == nil,
         let iface = UIApplication.shared.connectedScenes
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
    updateOrientationState()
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

  // MARK: - MethodChannel Dispatcher

  private func handleMethodCall(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    switch call.method {
    case "saveSecureData":
      let args = call.arguments as? [String: Any]
      guard let key = args?["key"] as? String, let value = args?["value"] as? String else {
        result(false)
        return
      }
      result(saveSecureData(key: key, value: value))
    case "readSecureData":
      let args = call.arguments as? [String: Any]
      guard let key = args?["key"] as? String else {
        result(nil)
        return
      }
      result(readSecureData(key: key))
    case "deleteSecureData":
      let args = call.arguments as? [String: Any]
      guard let key = args?["key"] as? String else {
        result(false)
        return
      }
      result(deleteSecureData(key: key))
    case "device":
      result(deviceDisplayName())
    case "appVersion":
      let short = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0.0"
      let build = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "1"
      result("\(short) (\(build))")
    case "countries":
      result(localizedCountriesMap())
    case "startCamera":
      startCamera(result: result)
    case "stopPreview":
      sessionQueue.async { [weak self] in
        guard let self = self else { return }
        if !self.isRecording {
          if self.session.isRunning {
            self.session.stopRunning()
          }
          self.motionManager.stopAccelerometerUpdates()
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
    case "inspectImu":
      let args = call.arguments as? [String: Any]
      guard let id = args?["id"] as? String else {
        result([:])
        return
      }
      result(countImuSamples(id: id))
    case "orientation":
      updateOrientationState()
      result(currentOrientation)
    case "playCue":
      let args = call.arguments as? [String: Any]
      let type = (args?["type"] as? String) ?? "tick"
      playCue(type)
      result(nil)
    case "speak":
      let args = call.arguments as? [String: Any]
      let text = (args?["text"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
      let lang = (args?["lang"] as? String) ?? "id-ID"
      if !text.isEmpty {
        speak(text: text, lang: lang, result: result)
      } else {
        result(nil)
      }
    case "stopSpeaking":
      stopSpeaking()
      result(nil)
    case "playCountdownAudio":
      playCountdownAudio()
      result(nil)
    case "stopCountdownAudio":
      stopCountdownAudio()
      result(nil)
    case "startRecording":
      let args = call.arguments as? [String: Any]
      let metadata = (args?["metadata"] as? [String: Any]) ?? [:]
      startRecording(metadata: metadata, result: result)
    case "stopRecording":
      stopRecording(result: result)
    case "history":
      result(loadHistory())
    case "deleteClip":
      let args = call.arguments as? [String: Any]
      guard let id = args?["id"] as? String, !id.isEmpty, !id.contains("/") && !id.contains("..") else {
        result(FlutterError(code: "INVALID", message: "ID klip tidak valid", details: nil))
        return
      }
      let dir = recordingsRoot.appendingPathComponent(id, isDirectory: true)
      do {
        if FileManager.default.fileExists(atPath: dir.path) {
          try FileManager.default.removeItem(at: dir)
        }
        result(true)
      } catch {
        result(FlutterError(code: "DELETE", message: error.localizedDescription, details: nil))
      }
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
      let customPath = args?["path"] as? String
      playClip(id: id, customPath: customPath, result: result)
    case "prepareUploadFiles":
      let args = call.arguments as? [String: Any]
      guard let id = args?["id"] as? String else {
        result(FlutterError(code: "INVALID", message: "Missing clip id", details: nil))
        return
      }
      let dir = recordingsRoot.appendingPathComponent(id, isDirectory: true)
      var payload: [String: Any] = [
        "video_path": dir.appendingPathComponent("video.mp4").path,
        "imu_path": dir.appendingPathComponent("imu.csv").path,
      ]
      let frameTsPath = dir.appendingPathComponent("frame_timestamps.csv").path
      if FileManager.default.fileExists(atPath: frameTsPath) {
        payload["frame_timestamps_path"] = frameTsPath
      }
      result(payload)
    case "cleanupUploadFiles":
      result(nil)
    case "sha256File":
      let args = call.arguments as? [String: Any]
      guard let path = args?["path"] as? String, !path.isEmpty else {
        result(FlutterError(code: "INVALID", message: "Missing file path", details: nil))
        return
      }
      DispatchQueue.global(qos: .userInitiated).async { [weak self] in
        let hash = self?.computeFileSHA256(url: URL(fileURLWithPath: path))
        DispatchQueue.main.async {
          if let hash = hash {
            result(hash)
          } else {
            result(FlutterError(code: "HASH", message: "Gagal menghitung SHA-256 berkas.", details: nil))
          }
        }
      }
    case "openPilot":
      if let urlStr = call.arguments as? String, let url = URL(string: urlStr) {
        DispatchQueue.main.async {
          UIApplication.shared.open(url)
        }
      }
      result(nil)
    case "importNarration":
      result(FlutterError(code: "UNSUPPORTED", message: "Impor narasi iOS belum diaktifkan di versi ini.", details: nil))
    case "consent":
      result(false)
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  private func deviceDisplayName() -> String {
    var systemInfo = utsname()
    uname(&systemInfo)
    let identifier = withUnsafePointer(to: &systemInfo.machine) {
      $0.withMemoryRebound(to: CChar.self, capacity: 1) {
        String(validatingUTF8: $0)
      }
    } ?? UIDevice.current.model
    return "Apple \(identifier)"
  }

  private func localizedCountriesMap() -> [String: String] {
    var map: [String: String] = [:]
    let locale = Locale.current
    for code in Locale.isoRegionCodes {
      if let name = locale.localizedString(forRegionCode: code), !name.isEmpty {
        map[code] = name
      }
    }
    return map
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
      AudioServicesPlaySystemSound(1057)
    }
  }

  private func speak(text: String, lang: String, result: @escaping FlutterResult) {
    DispatchQueue.main.async { [weak self] in
      guard let self = self else {
        result(nil)
        return
      }
      if let prev = self.pendingSpeechResult {
        self.pendingSpeechResult = nil
        prev(nil)
      }
      if self.speechSynthesizer.isSpeaking {
        self.speechSynthesizer.stopSpeaking(at: .immediate)
      }
      self.pendingSpeechResult = result
      let utterance = AVSpeechUtterance(string: text)
      utterance.voice = AVSpeechSynthesisVoice(language: lang)
        ?? AVSpeechSynthesisVoice(language: "id-ID")
      utterance.rate = AVSpeechUtteranceDefaultSpeechRate * 1.05
      utterance.volume = 1.0
      self.speechSynthesizer.speak(utterance)
    }
  }

  private func stopSpeaking() {
    DispatchQueue.main.async { [weak self] in
      guard let self = self else { return }
      if self.speechSynthesizer.isSpeaking {
        self.speechSynthesizer.stopSpeaking(at: .immediate)
      }
      if let prev = self.pendingSpeechResult {
        self.pendingSpeechResult = nil
        prev(nil)
      }
    }
  }

  func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
    DispatchQueue.main.async { [weak self] in
      guard let self = self else { return }
      if let prev = self.pendingSpeechResult {
        self.pendingSpeechResult = nil
        prev(nil)
      }
    }
  }

  func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didCancel utterance: AVSpeechUtterance) {
    DispatchQueue.main.async { [weak self] in
      guard let self = self else { return }
      if let prev = self.pendingSpeechResult {
        self.pendingSpeechResult = nil
        prev(nil)
      }
    }
  }

  private func playCountdownAudio() {
    DispatchQueue.main.async { [weak self] in
      guard let self = self else { return }
      self.countdownPlayer?.stop()
      self.countdownPlayer = nil
      guard let url = self.countdownAudioUrl else {
        self.playCue("tick")
        return
      }
      self.configureAudioSession()
      if let player = try? AVAudioPlayer(contentsOf: url) {
        player.volume = 1.0
        player.prepareToPlay()
        player.play()
        self.countdownPlayer = player
      } else {
        self.playCue("tick")
      }
    }
  }

  private func stopCountdownAudio() {
    DispatchQueue.main.async { [weak self] in
      self?.countdownPlayer?.stop()
      self?.countdownPlayer = nil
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

  // MARK: - Camera Setup & Recording

  private func configureAudioSession() {
    let audioSession = AVAudioSession.sharedInstance()
    do {
      try audioSession.setCategory(
        .playAndRecord,
        mode: .default,
        options: [.defaultToSpeaker, .allowBluetooth, .mixWithOthers]
      )
      try audioSession.setActive(true)
      try? audioSession.overrideOutputAudioPort(.speaker)
    } catch {
      // Continue even if audio session category cannot be customized.
    }
  }

  private func startCamera(result: @escaping FlutterResult) {
    AVCaptureDevice.requestAccess(for: .video) { [weak self] videoGranted in
      guard videoGranted else {
        DispatchQueue.main.async {
          result(FlutterError(code: "PERMISSION", message: "Izin kamera diperlukan.", details: nil))
        }
        return
      }
      AVCaptureDevice.requestAccess(for: .audio) { [weak self] _ in
        guard let self = self else { return }
        self.sessionQueue.async {
          self.configureAudioSession()
          self.configureSession(preferWide: true) { err in
            DispatchQueue.main.async {
              if let err = err {
                result(FlutterError(code: "CAMERA", message: err.localizedDescription, details: nil))
              } else {
                UIApplication.shared.isIdleTimerDisabled = true
                if self.motionManager.isAccelerometerAvailable && !self.isRecording {
                  self.motionManager.accelerometerUpdateInterval = 0.2
                  self.motionManager.startAccelerometerUpdates()
                }
                self.updateOrientationState()
                result(self.capabilitiesPayload())
              }
            }
          }
        }
      }
    }
  }

  private func configureSession(preferWide: Bool, completion: @escaping (Error?) -> Void) {
    session.automaticallyConfiguresApplicationAudioSession = false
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
        if let conn = newMovieOutput.connection(with: .video) {
          if conn.isVideoStabilizationSupported {
            conn.preferredVideoStabilizationMode = .off
          }
          if newMovieOutput.availableVideoCodecTypes.contains(.h264) {
            newMovieOutput.setOutputSettings([AVVideoCodecKey: AVVideoCodecType.h264], for: conn)
          }
        }
      }

      let newDataOutput = AVCaptureVideoDataOutput()
      newDataOutput.alwaysDiscardsLateVideoFrames = true
      newDataOutput.videoSettings = [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA]
      newDataOutput.setSampleBufferDelegate(self, queue: videoDataQueue)
      if session.canAddOutput(newDataOutput) {
        session.addOutput(newDataOutput)
        videoDataOutput = newDataOutput
        if let dataConn = newDataOutput.connection(with: .video),
           dataConn.isCameraIntrinsicMatrixDeliverySupported {
          dataConn.isCameraIntrinsicMatrixDeliveryEnabled = true
        }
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

  private func countImuSamples(id: String) -> [String: Int] {
    let csvUrl = recordingsRoot.appendingPathComponent(id, isDirectory: true).appendingPathComponent("imu.csv")
    guard let content = try? String(contentsOf: csvUrl, encoding: .utf8) else { return [:] }
    var accel = 0
    var gyro = 0
    var last: [String: Int64] = [:]
    var header = true
    for rawLine in content.split(whereSeparator: \.isNewline) {
      let line = rawLine.trimmingCharacters(in: .whitespacesAndNewlines)
      if header {
        if line != "timestamp,sensor,x,y,z" { return [:] }
        header = false
        continue
      }
      let fields = line.split(separator: ",")
      if fields.count != 5 { return [:] }
      let sensor = String(fields[1])
      if sensor != "ACCEL" && sensor != "GYRO" { return [:] }
      guard let ts = Int64(fields[0]), ts > (last[sensor] ?? 0) else { return [:] }
      for i in 2...4 {
        guard let v = Double(fields[i]), v.isFinite else { return [:] }
      }
      last[sensor] = ts
      if sensor == "ACCEL" { accel += 1 } else { gyro += 1 }
    }
    return ["ACCEL": accel, "GYRO": gyro]
  }

  private func startRecording(metadata: [String: Any], result: @escaping FlutterResult) {
    updateOrientationState()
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
      enriched["device"] = deviceDisplayName()
      let metaData = try JSONSerialization.data(withJSONObject: enriched, options: [.prettyPrinted])
      try metaData.write(to: dir.appendingPathComponent("metadata.json"))

      let csvUrl = dir.appendingPathComponent("imu.csv")
      FileManager.default.createFile(atPath: csvUrl.path, contents: "timestamp,sensor,x,y,z\n".data(using: .utf8))
      imuFileHandle = try FileHandle(forWritingTo: csvUrl)
      imuFileHandle?.seekToEndOfFile()

      let frameTsUrl = dir.appendingPathComponent("frame_timestamps.csv")
      FileManager.default.createFile(atPath: frameTsUrl.path, contents: "frame_index,pts_ns\n".data(using: .utf8))
      frameTsFileHandle = try FileHandle(forWritingTo: frameTsUrl)
      frameTsFileHandle?.seekToEndOfFile()
    } catch {
      result(FlutterError(code: "START", message: error.localizedDescription, details: nil))
      return
    }

    currentMount = (metadata["mount"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? "head_mount"
    if currentMount.isEmpty { currentMount = "head_mount" }
    if let uid = metadata["owner_user_id"] {
      let uidStr = "\(uid)".trimmingCharacters(in: .whitespacesAndNewlines)
      currentOwnerUserId = uidStr.isEmpty ? nil : uidStr
    } else {
      currentOwnerUserId = nil
    }
    if let email = metadata["owner_email"] as? String {
      let cleanEmail = email.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
      if !cleanEmail.isEmpty, let emailData = cleanEmail.data(using: .utf8) {
        currentOwnerEmailSha256 = SHA256.hash(data: emailData).map { String(format: "%02x", $0) }.joined()
      } else {
        currentOwnerEmailSha256 = nil
      }
    } else {
      currentOwnerEmailSha256 = nil
    }
    currentSessionId = sessionId
    currentSessionDir = dir
    lastFinalization = nil
    accelSamples = 0
    gyroSamples = 0
    lastAccelNs = 0
    lastGyroNs = 0
    imuFirstNs = 0
    imuLastNs = 0
    accelDeltaCount = 0
    accelDeltaMean = 0
    accelDeltaM2 = 0
    videoFrameIndex = 0
    videoFirstPtsNs = 0
    videoLastPtsNs = 0
    intrinsicsCaptured = false
    capturedFx = nil
    capturedFy = nil
    capturedCx = nil
    capturedCy = nil
    capturedIntrinsicsSource = "avfoundation_fov_fallback"
    handFramesAnalyzed = 0
    handFramesDetected = 0
    lastQualitySampleSec = 0
    blurScoreSum = 0
    blurScoreCount = 0
    blurScoreMin = Double.greatestFiniteMagnitude
    blurryFrameCount = 0
    faceFramesAnalyzed = 0
    faceFramesDetected = 0
    faceTimestampsMs = []
    sessionStartedAtNs = Int64(ProcessInfo.processInfo.systemUptime * 1_000_000_000)
    isRecording = true

    DispatchQueue.main.async {
      UIApplication.shared.isIdleTimerDisabled = true
    }

    startImu()

    let partialUrl = dir.appendingPathComponent("recording.partial.mov")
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
        var ts = Int64(d.timestamp * 1_000_000_000)
        if ts <= self.lastAccelNs { ts = self.lastAccelNs + 1 }
        if self.lastAccelNs > 0 {
          let dt = Double(ts - self.lastAccelNs)
          self.accelDeltaCount += 1
          let delta = dt - self.accelDeltaMean
          self.accelDeltaMean += delta / Double(self.accelDeltaCount)
          let delta2 = dt - self.accelDeltaMean
          self.accelDeltaM2 += delta * delta2
        }
        self.lastAccelNs = ts
        if self.imuFirstNs == 0 || ts < self.imuFirstNs { self.imuFirstNs = ts }
        if ts > self.imuLastNs { self.imuLastNs = ts }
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
        var ts = Int64(d.timestamp * 1_000_000_000)
        if ts <= self.lastGyroNs { ts = self.lastGyroNs + 1 }
        self.lastGyroNs = ts
        if self.imuFirstNs == 0 || ts < self.imuFirstNs { self.imuFirstNs = ts }
        if ts > self.imuLastNs { self.imuLastNs = ts }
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
    imuQueue.waitUntilAllOperationsAreFinished()
    try? imuFileHandle?.close()
    imuFileHandle = nil
    videoDataQueue.sync {
      try? self.frameTsFileHandle?.close()
      self.frameTsFileHandle = nil
    }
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
    remuxToMp4(source: outputFileURL, destination: finalUrl) { [weak self] remuxError in
      guard let self = self else { return }
      try? FileManager.default.removeItem(at: outputFileURL)
      if let remuxError = remuxError {
        self.finishCapture(data: nil, error: remuxError.localizedDescription)
        return
      }
      do {
        let specs = self.buildSpecs(url: finalUrl)
        let specsData = try JSONSerialization.data(withJSONObject: specs, options: [.prettyPrinted])
        try specsData.write(to: dir.appendingPathComponent("specs.json"))

        let specW = Double((specs["width"] as? Int) ?? 1920)
        let specH = Double((specs["height"] as? Int) ?? 1080)
        let hfovDeg = Double(self.activeDevice?.activeFormat.videoFieldOfView ?? 0)
        var fx = self.capturedFx
        var fy = self.capturedFy
        var cx = self.capturedCx
        var cy = self.capturedCy
        if fx == nil, hfovDeg > 1.0 {
          let rad = hfovDeg * Double.pi / 180.0
          let estF = (specW / 2.0) / tan(rad / 2.0)
          fx = estF
          fy = estF
          cx = specW / 2.0
          cy = specH / 2.0
        }

        let meanRateHz = self.accelDeltaMean > 0 ? (1_000_000_000.0 / self.accelDeltaMean) : 0.0
        let jitterStdNs = self.accelDeltaCount > 1
          ? sqrt(self.accelDeltaM2 / Double(self.accelDeltaCount - 1))
          : 0.0
        let startOffsetMs = (self.videoFirstPtsNs > 0 && self.imuFirstNs > 0)
          ? Double(self.videoFirstPtsNs - self.imuFirstNs) / 1_000_000.0
          : 0.0

        let handRatio = self.handFramesAnalyzed > 0
          ? Double(self.handFramesDetected) / Double(self.handFramesAnalyzed)
          : 0.0
        let faceRatio = self.faceFramesAnalyzed > 0
          ? Double(self.faceFramesDetected) / Double(self.faceFramesAnalyzed)
          : 0.0
        let blurMean = self.blurScoreCount > 0
          ? self.blurScoreSum / Double(self.blurScoreCount)
          : 0.0
        let blurMin = self.blurScoreCount > 0 ? self.blurScoreMin : 0.0
        let blurryRatio = self.blurScoreCount > 0
          ? Double(self.blurryFrameCount) / Double(self.blurScoreCount)
          : 0.0

        var cameraBlock: [String: Any] = [
          "mount": self.currentMount,
          "lens": self.isUsingWide ? "ultra_wide_0.5x" : "wide_1x",
          "width": Int(specW),
          "height": Int(specH),
          "hfov_deg": (hfovDeg * 100).rounded() / 100,
          "intrinsics_source": self.capturedIntrinsicsSource,
        ]
        if let fx = fx, let fy = fy, let cx = cx, let cy = cy {
          cameraBlock["fx"] = (fx * 100).rounded() / 100
          cameraBlock["fy"] = (fy * 100).rounded() / 100
          cameraBlock["cx"] = (cx * 100).rounded() / 100
          cameraBlock["cy"] = (cy * 100).rounded() / 100
        }

        let videoSha256 = self.computeFileSHA256(url: finalUrl)
        let imuSha256 = self.computeFileSHA256(url: dir.appendingPathComponent("imu.csv"))
        let frameTsSha256 = self.computeFileSHA256(url: dir.appendingPathComponent("frame_timestamps.csv"))

        var integrityBlock: [String: Any] = [
          "signature_algorithm": "SHA256withECDSA",
        ]
        if let videoSha256 = videoSha256 {
          integrityBlock["video_sha256"] = videoSha256
        }
        if let imuSha256 = imuSha256 {
          integrityBlock["imu_sha256"] = imuSha256
        }
        if let frameTsSha256 = frameTsSha256 {
          integrityBlock["frame_timestamps_sha256"] = frameTsSha256
        }

        var ownershipBlock: [String: Any] = [
          "app_bundle_id": Bundle.main.bundleIdentifier ?? "com.kamerakita.mobile",
        ]
        if let uid = self.currentOwnerUserId {
          ownershipBlock["owner_user_id"] = uid
        }
        if let emailSha = self.currentOwnerEmailSha256 {
          ownershipBlock["owner_email_sha256"] = emailSha
        }

        let appAttestSupported = DCAppAttestService.shared.isSupported

        var manifest: [String: Any] = [
          "schema_version": "3.3",
          "platform": "ios",
          "session_id": sessionId,
          "device": self.deviceDisplayName(),
          "session_started_at_ns": self.sessionStartedAtNs,
          "ownership": ownershipBlock,
          "sync": [
            "clock_source": "mach_absolute_time",
            "video_first_pts_ns": self.videoFirstPtsNs,
            "video_last_pts_ns": self.videoLastPtsNs,
            "imu_first_ns": self.imuFirstNs,
            "imu_last_ns": self.imuLastNs,
            "start_offset_ms": (startOffsetMs * 100).rounded() / 100,
            "video_frames_logged": self.videoFrameIndex,
          ],
          "camera": cameraBlock,
          "imu": [
            "accel_samples": self.accelSamples,
            "gyro_samples": self.gyroSamples,
            "actual_mean_rate_hz": (meanRateHz * 100).rounded() / 100,
            "jitter_stddev_ns": Int64(jitterStdNs.rounded()),
          ],
          "quality": [
            "hand_frames_analyzed": self.handFramesAnalyzed,
            "hand_frames_detected": self.handFramesDetected,
            "hand_in_frame_ratio": (handRatio * 1000).rounded() / 1000,
            "face_frames_analyzed": self.faceFramesAnalyzed,
            "face_frames_detected": self.faceFramesDetected,
            "face_frame_ratio": (faceRatio * 1000).rounded() / 1000,
            "face_pii_detected": self.faceFramesDetected > 0,
            "face_timestamps_ms": self.faceTimestampsMs,
            "blur_score_mean": (blurMean * 10).rounded() / 10,
            "blur_score_min": (blurMin * 10).rounded() / 10,
            "blurry_frame_ratio": (blurryRatio * 1000).rounded() / 1000,
          ],
          "integrity": integrityBlock,
          "specs": specs,
        ]

        let signed = self.signManifestPayload(manifest)
        integrityBlock["manifest_sha256"] = signed.manifestSha256
        if let pem = signed.publicKeyPem {
          integrityBlock["public_key_pem"] = pem
        }
        if let sig = signed.signatureHex {
          integrityBlock["signature"] = sig
        }
        manifest["integrity"] = integrityBlock
        manifest["device_trust"] = [
          "hardware_backed": signed.hardwareBacked,
          "security_level": signed.hardwareBacked ? "SECURE_ENCLAVE" : "KEYCHAIN",
          "key_tag": self.signingKeyTag,
          "app_attest_supported": appAttestSupported,
          "attestation_status": appAttestSupported ? "APP_ATTEST_READY" : "KEYCHAIN_SIGNED",
        ]

        let manifestData = try JSONSerialization.data(
          withJSONObject: manifest,
          options: [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        )
        try manifestData.write(to: dir.appendingPathComponent("manifest.json"))

        self.finishCapture(data: ["id": sessionId, "directory": dir.path], error: nil)
      } catch {
        self.finishCapture(data: nil, error: error.localizedDescription)
      }
    }
  }

  private func remuxToMp4(source: URL, destination: URL, completion: @escaping (Error?) -> Void) {
    if FileManager.default.fileExists(atPath: destination.path) {
      try? FileManager.default.removeItem(at: destination)
    }
    let asset = AVURLAsset(url: source)
    guard let exporter = AVAssetExportSession(asset: asset, presetName: AVAssetExportPresetPassthrough) else {
      do {
        try FileManager.default.moveItem(at: source, to: destination)
        completion(nil)
      } catch {
        completion(error)
      }
      return
    }
    exporter.outputURL = destination
    exporter.outputFileType = .mp4
    exporter.shouldOptimizeForNetworkUse = true
    exporter.exportAsynchronously {
      if exporter.status == .completed {
        completion(nil)
      } else {
        // Fallback: move original file if passthrough export fails on specific codecs
        do {
          if FileManager.default.fileExists(atPath: destination.path) {
            try? FileManager.default.removeItem(at: destination)
          }
          try FileManager.default.moveItem(at: source, to: destination)
          completion(nil)
        } catch {
          completion(exporter.error ?? error)
        }
      }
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

  // MARK: - Live Frame Sync, Intrinsics, MediaPipe (~4 FPS), Blur & Face PII (~1 FPS)

  private func computeBlurScoreBGRA(_ pixelBuffer: CVPixelBuffer) -> Double {
    CVPixelBufferLockBaseAddress(pixelBuffer, .readOnly)
    defer { CVPixelBufferUnlockBaseAddress(pixelBuffer, .readOnly) }
    guard let baseAddr = CVPixelBufferGetBaseAddress(pixelBuffer) else { return 0 }
    let width = CVPixelBufferGetWidth(pixelBuffer)
    let height = CVPixelBufferGetHeight(pixelBuffer)
    let bytesPerRow = CVPixelBufferGetBytesPerRow(pixelBuffer)
    guard width >= 16, height >= 16 else { return 0 }

    let targetW = min(160, width)
    let targetH = min(90, height)
    let stepX = max(1, width / targetW)
    let stepY = max(1, height / targetH)
    let gridW = width / stepX
    let gridH = height / stepY
    guard gridW >= 3, gridH >= 3 else { return 0 }

    let ptr = baseAddr.assumingMemoryBound(to: UInt8.self)
    var gray = [Int](repeating: 0, count: gridW * gridH)
    for gy in 0..<gridH {
      let rowOffset = (gy * stepY) * bytesPerRow
      let gRow = gy * gridW
      for gx in 0..<gridW {
        let px = rowOffset + (gx * stepX) * 4
        let b = Int(ptr[px])
        let g = Int(ptr[px + 1])
        let r = Int(ptr[px + 2])
        gray[gRow + gx] = (77 * r + 150 * g + 29 * b) >> 8
      }
    }

    var sum: Double = 0
    var sumSq: Double = 0
    var count = 0
    for y in 1..<(gridH - 1) {
      let row = y * gridW
      for x in 1..<(gridW - 1) {
        let c = gray[row + x]
        let lap = Double(4 * c - gray[row + x - 1] - gray[row + x + 1] - gray[row - gridW + x] - gray[row + gridW + x])
        sum += lap
        sumSq += lap * lap
        count += 1
      }
    }
    guard count > 0 else { return 0 }
    let mean = sum / Double(count)
    return max(0, (sumSq / Double(count)) - (mean * mean))
  }

  func captureOutput(_ output: AVCaptureOutput, didOutput sampleBuffer: CMSampleBuffer, from connection: AVCaptureConnection) {
    let now = CACurrentMediaTime()

    if isRecording {
      let pts = CMSampleBufferGetPresentationTimeStamp(sampleBuffer)
      let ptsSec = CMTimeGetSeconds(pts)
      if ptsSec.isFinite {
        let ptsNs = Int64(ptsSec * 1_000_000_000)
        if videoFirstPtsNs == 0 { videoFirstPtsNs = ptsNs }
        videoLastPtsNs = ptsNs
        let line = "\(videoFrameIndex),\(ptsNs)\n"
        if let bytes = line.data(using: .utf8) {
          frameTsFileHandle?.write(bytes)
        }
        videoFrameIndex += 1
      }

      if !intrinsicsCaptured {
        if let rawMatrix = CMGetAttachment(sampleBuffer, key: kCMSampleBufferAttachmentKey_CameraIntrinsicMatrix, attachmentModeOut: nil) as? Data,
           rawMatrix.count >= MemoryLayout<matrix_float3x3>.size {
          let matrix = rawMatrix.withUnsafeBytes { $0.load(as: matrix_float3x3.self) }
          capturedFx = Double(matrix.columns.0.x)
          capturedFy = Double(matrix.columns.1.y)
          capturedCx = Double(matrix.columns.2.x)
          capturedCy = Double(matrix.columns.2.y)
          capturedIntrinsicsSource = "avfoundation_matrix"
          intrinsicsCaptured = true
        }
      }

      // ~1 FPS Blur + Face PII sampling
      if now - lastQualitySampleSec >= 1.0, let pixelBuffer = CMSampleBufferGetImageBuffer(sampleBuffer) {
        lastQualitySampleSec = now
        let blur = computeBlurScoreBGRA(pixelBuffer)
        blurScoreSum += blur
        blurScoreCount += 1
        if blur < blurScoreMin { blurScoreMin = blur }
        if blur < 40.0 { blurryFrameCount += 1 }

        let cgOrientation: CGImagePropertyOrientation
        switch currentOrientation {
        case "LANDSCAPE_LEFT":
          cgOrientation = .up
        case "LANDSCAPE_RIGHT":
          cgOrientation = .down
        default:
          cgOrientation = .right
        }
        let handler = VNImageRequestHandler(cvPixelBuffer: pixelBuffer, orientation: cgOrientation, options: [:])
        do {
          try handler.perform([faceDetectRequest])
          faceFramesAnalyzed += 1
          if let results = faceDetectRequest.results, !results.isEmpty {
            faceFramesDetected += 1
            if faceTimestampsMs.count < 600 && videoFirstPtsNs > 0 {
              let elapsedMs = max(0, Int((videoLastPtsNs - videoFirstPtsNs) / 1_000_000))
              faceTimestampsMs.append(elapsedMs)
            }
          }
        } catch {
          // Ignore single-frame Vision errors
        }
      }
    }

    #if canImport(MediaPipeTasksVision)
    guard let handLandmarker = handLandmarker else { return }
    if now - lastAnalyzedMs < 0.25 { return }
    lastAnalyzedMs = now

    let imgOrientation: UIImage.Orientation
    switch currentOrientation {
    case "LANDSCAPE_LEFT":
      imgOrientation = .up
    case "LANDSCAPE_RIGHT":
      imgOrientation = .down
    default:
      imgOrientation = .right
    }

    guard let mpImage = try? MPImage(sampleBuffer: sampleBuffer, orientation: imgOrientation) else { return }
    let tsMs = Int(now * 1000)
    if let res = try? handLandmarker.detect(videoFrame: mpImage, timestampInMilliseconds: tsMs) {
      let count = res.landmarks.count
      if isRecording {
        handFramesAnalyzed += 1
        if count > 0 { handFramesDetected += 1 }
      }
      if count != lastReportedHands {
        lastReportedHands = count
        DispatchQueue.main.async { [weak self] in
          self?.perceptionSink?(["hands": count])
        }
      }
    }
    #endif
  }

  // MARK: - MP4 Inspector, Playback & History

  private func computeFileSHA256(url: URL) -> String? {
    guard let handle = try? FileHandle(forReadingFrom: url) else { return nil }
    defer { try? handle.close() }
    var hasher = SHA256()
    let chunkSize = 1024 * 1024 // 1 MB streaming buffer
    while autoreleasepool(invoking: {
      let data = handle.readData(ofLength: chunkSize)
      if data.isEmpty { return false }
      hasher.update(data: data)
      return true
    }) {}
    let digest = hasher.finalize()
    return digest.map { String(format: "%02x", $0) }.joined()
  }

  // MARK: - Hardware-Backed ECDSA P-256 Manifest Signing (Secure Enclave / Keychain)

  private func getOrCreateSigningKey() -> (key: SecKey, hardwareBacked: Bool)? {
    guard let tagData = signingKeyTag.data(using: .utf8) else { return nil }
    let query: [String: Any] = [
      kSecClass as String: kSecClassKey,
      kSecAttrApplicationTag as String: tagData,
      kSecAttrKeyType as String: kSecAttrKeyTypeECSECPrimeRandom,
      kSecReturnRef as String: true,
    ]
    var item: CFTypeRef?
    if SecItemCopyMatching(query as CFDictionary, &item) == errSecSuccess, let existing = item {
      let key = existing as! SecKey
      let attrs = SecKeyCopyAttributes(key) as? [String: Any]
      let tokenId = attrs?[kSecAttrTokenID as String] as? String
      return (key, tokenId == (kSecAttrTokenIDSecureEnclave as String))
    }

    // 1. Try Secure Enclave hardware-backed P-256 key first
    if let access = SecAccessControlCreateWithFlags(
      kCFAllocatorDefault,
      kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly,
      .privateKeyUsage,
      nil
    ) {
      let seAttrs: [String: Any] = [
        kSecAttrKeyType as String: kSecAttrKeyTypeECSECPrimeRandom,
        kSecAttrKeySizeInBits as String: 256,
        kSecAttrTokenID as String: kSecAttrTokenIDSecureEnclave,
        kSecPrivateKeyAttrs as String: [
          kSecAttrIsPermanent as String: true,
          kSecAttrApplicationTag as String: tagData,
          kSecAttrAccessControl as String: access,
        ],
      ]
      var seError: Unmanaged<CFError>?
      if let key = SecKeyCreateRandomKey(seAttrs as CFDictionary, &seError) {
        return (key, true)
      }
    }

    // 2. Fallback to persistent Keychain ECDSA P-256 key
    let kcAttrs: [String: Any] = [
      kSecAttrKeyType as String: kSecAttrKeyTypeECSECPrimeRandom,
      kSecAttrKeySizeInBits as String: 256,
      kSecPrivateKeyAttrs as String: [
        kSecAttrIsPermanent as String: true,
        kSecAttrApplicationTag as String: tagData,
        kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly,
      ],
    ]
    var kcError: Unmanaged<CFError>?
    if let key = SecKeyCreateRandomKey(kcAttrs as CFDictionary, &kcError) {
      return (key, false)
    }
    return nil
  }

  private func exportPublicKeyPem(privateKey: SecKey) -> String? {
    guard let pubKey = SecKeyCopyPublicKey(privateKey) else { return nil }
    var error: Unmanaged<CFError>?
    guard let rawX963 = SecKeyCopyExternalRepresentation(pubKey, &error) as Data? else { return nil }
    // ASN.1 DER SubjectPublicKeyInfo header for secp256r1 (P-256) uncompressed point (65 bytes)
    let spkiHeaderBytes: [UInt8] = [
      0x30, 0x59, 0x30, 0x13, 0x06, 0x07, 0x2a, 0x86,
      0x48, 0xce, 0x3d, 0x02, 0x01, 0x06, 0x08, 0x2a,
      0x86, 0x48, 0xce, 0x3d, 0x03, 0x01, 0x07, 0x03,
      0x42, 0x00,
    ]
    var der = Data(spkiHeaderBytes)
    der.append(rawX963)
    let b64 = der.base64EncodedString(options: [.lineLength64Characters, .endLineWithLineFeed])
    return "-----BEGIN PUBLIC KEY-----\n\(b64)\n-----END PUBLIC KEY-----"
  }

  private func signManifestPayload(_ baseManifest: [String: Any]) -> (manifestSha256: String, signatureHex: String?, publicKeyPem: String?, hardwareBacked: Bool) {
    let keyPair = getOrCreateSigningKey()
    let hardwareBacked = keyPair?.hardwareBacked ?? false
    let publicKeyPem = keyPair.flatMap { exportPublicKeyPem(privateKey: $0.key) }

    var toHash = baseManifest
    if var integrity = toHash["integrity"] as? [String: Any] {
      integrity["signature_algorithm"] = "SHA256withECDSA"
      if let pem = publicKeyPem {
        integrity["public_key_pem"] = pem
      }
      toHash["integrity"] = integrity
    }

    let canonicalData = (try? JSONSerialization.data(
      withJSONObject: toHash,
      options: [.sortedKeys, .withoutEscapingSlashes]
    )) ?? Data()
    let digest = SHA256.hash(data: canonicalData)
    let manifestSha256 = digest.map { String(format: "%02x", $0) }.joined()

    var signatureHex: String? = nil
    if let privateKey = keyPair?.key {
      var signError: Unmanaged<CFError>?
      if let sigData = SecKeyCreateSignature(
        privateKey,
        .ecdsaSignatureMessageX962SHA256,
        canonicalData as CFData,
        &signError
      ) as Data? {
        signatureHex = sigData.map { String(format: "%02x", $0) }.joined()
      }
    }
    return (manifestSha256, signatureHex, publicKeyPem, hardwareBacked)
  }

  private func buildSpecs(url: URL) -> [String: Any] {
    let asset = AVURLAsset(url: url)
    let durationSec = CMTimeGetSeconds(asset.duration)
    let durationMs = durationSec.isFinite ? Int(durationSec * 1000) : 0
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
      "frames": durationSec.isFinite ? Int(fps * durationSec) : 0,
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

  private func playClip(id: String, customPath: String?, result: @escaping FlutterResult) {
    let videoUrl: URL
    if let customPath = customPath, !customPath.isEmpty {
      videoUrl = URL(fileURLWithPath: customPath)
    } else {
      videoUrl = recordingsRoot.appendingPathComponent(id, isDirectory: true).appendingPathComponent("video.mp4")
    }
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
      var ownerUserId: String? = nil
      var ownerEmail: String? = nil
      if let metaData = try? Data(contentsOf: dir.appendingPathComponent("metadata.json")),
         let meta = try? JSONSerialization.jsonObject(with: metaData) as? [String: Any] {
        if let name = meta["task_name"] as? String {
          taskName = name
        }
        if let uid = meta["owner_user_id"] {
          let uidStr = "\(uid)".trimmingCharacters(in: .whitespacesAndNewlines)
          if !uidStr.isEmpty { ownerUserId = uidStr }
        }
        if let email = meta["owner_email"] as? String {
          let emailStr = email.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
          if !emailStr.isEmpty { ownerEmail = emailStr }
        }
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
      var entry: [String: Any] = [
        "id": dir.lastPathComponent,
        "time": Int(created.timeIntervalSince1970 * 1000),
        "directory": dir.path,
        "task": taskName,
        "duration_ms": durationMs,
        "uploaded": uploaded,
      ]
      if let ownerUserId = ownerUserId {
        entry["owner_user_id"] = ownerUserId
      }
      if let ownerEmail = ownerEmail {
        entry["owner_email"] = ownerEmail
      }
      items.append(entry)
    }
    return items.sorted { ($0["time"] as? Int ?? 0) > ($1["time"] as? Int ?? 0) }
  }
}
