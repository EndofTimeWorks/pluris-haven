import BackgroundTasks
import Flutter
import UIKit
import UniformTypeIdentifiers

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  private var fileDialogHandler: NativeFileDialogHandler?
  private var backgroundEngine: FlutterEngine?
  private var backgroundChannel: FlutterMethodChannel?
  private var backgroundTaskActive = false
  private let backgroundTaskIdentifier = "works.endoftime.plurishaven.import_archive"
  private let backgroundCallbackKey = "pluris_haven_background_callback"
  private let backgroundCallbackBuildKey = "pluris_haven_background_callback_build"
  private let backgroundRetryCountKey = "pluris_haven_background_retry_count"

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    // A killed process cannot run Dart's per-file cleanup. Clear any
    // plaintext import staging left by an interrupted previous session.
    try? FileManager.default.removeItem(
      at: FileManager.default.temporaryDirectory
        .appendingPathComponent("pluris-haven-picked-files", isDirectory: true)
    )
    try? FileManager.default.removeItem(
      at: FileManager.default.temporaryDirectory
        .appendingPathComponent("pluris-haven-avatar-shares", isDirectory: true)
    )
    excludePrivateDataFromBackup()
    BGTaskScheduler.shared.register(
      forTaskWithIdentifier: backgroundTaskIdentifier,
      using: DispatchQueue.main
    ) { [weak self] task in
      guard let processingTask = task as? BGProcessingTask else {
        task.setTaskCompleted(success: false)
        return
      }
      self?.runBackgroundImport(processingTask)
    }
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    let channel = FlutterMethodChannel(
      name: "works.endoftime.plurishaven/file_dialog",
      binaryMessenger: engineBridge.applicationRegistrar.messenger()
    )
    let handler = NativeFileDialogHandler(presenter: { [weak self] in
      self?.topViewController()
    })
    channel.setMethodCallHandler(handler.handle)
    fileDialogHandler = handler
    let backgroundControl = FlutterMethodChannel(
      name: "works.endoftime.plurishaven/background_tasks",
      binaryMessenger: engineBridge.applicationRegistrar.messenger()
    )
    backgroundControl.setMethodCallHandler(handleBackgroundControl)
    let timezoneChannel = FlutterMethodChannel(
      name: "works.endoftime.plurishaven/timezone",
      binaryMessenger: engineBridge.applicationRegistrar.messenger()
    )
    timezoneChannel.setMethodCallHandler(handleTimezoneCall)
    let screenCaptureChannel = FlutterMethodChannel(
      name: "works.endoftime.plurishaven/screen_capture",
      binaryMessenger: engineBridge.applicationRegistrar.messenger()
    )
    screenCaptureChannel.setMethodCallHandler { call, result in
      guard call.method == "setEnabled",
            let enabled = (call.arguments as? [String: Any])?["enabled"] as? Bool
      else {
        result(FlutterMethodNotImplemented)
        return
      }
      UserDefaults.standard.set(enabled, forKey: "pluris_haven_screen_capture_protection")
      NotificationCenter.default.post(
        name: .plurisHavenScreenCaptureProtectionChanged,
        object: nil,
        userInfo: ["enabled": enabled]
      )
      result(nil)
    }
  }

  // The keychain key is device-bound, so backing up encrypted local files or
  // the old provisioning marker cannot provide a restorable installation.
  private func excludePrivateDataFromBackup() {
    let manager = FileManager.default
    let support = manager.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
    let documents = manager.urls(for: .documentDirectory, in: .userDomainMask).first
    for directory in [
      support,
      documents?.appendingPathComponent("avatars", isDirectory: true),
    ].compactMap({ $0 }) {
      do {
        try PrivateBackupExclusion.excludeDirectory(directory)
      } catch {
        NSLog("Pluris Haven: could not exclude private directory from backup")
      }
    }
    for file in [
      support?.appendingPathComponent(".pluris-haven-master-key-v1"),
      documents?.appendingPathComponent(".pluris-haven-master-key-v1"),
    ].compactMap({ $0 }) {
      do {
        try PrivateBackupExclusion.excludeExistingFile(file)
      } catch {
        NSLog("Pluris Haven: could not exclude key marker from backup")
      }
    }
  }

  private func handleTimezoneCall(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    if call.method == "getLocalTimezone" {
      result(TimeZone.current.identifier)
    } else {
      result(FlutterMethodNotImplemented)
    }
  }

  private func topViewController() -> UIViewController? {
    let activeWindows = UIApplication.shared.connectedScenes
      .compactMap { $0 as? UIWindowScene }
      .filter {
        $0.activationState == .foregroundActive ||
          $0.activationState == .foregroundInactive
      }
      .flatMap(\.windows)
    let activeWindow = activeWindows.first(where: \.isKeyWindow) ?? activeWindows.first
    var controller = activeWindow?.rootViewController
    while let presented = controller?.presentedViewController {
      controller = presented
    }
    return controller
  }

  private func handleBackgroundControl(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    let arguments = call.arguments as? [String: Any]
    switch call.method {
    case "initialize":
      guard let handle = (arguments?["callbackHandle"] as? NSNumber)?.int64Value else {
        result(FlutterError(code: "invalid_callback", message: "Missing background callback handle.", details: nil))
        return
      }
      UserDefaults.standard.set(handle, forKey: backgroundCallbackKey)
      UserDefaults.standard.set(Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion"), forKey: backgroundCallbackBuildKey)
      result(nil)
    case "scheduleImport":
      BGTaskScheduler.shared.cancel(taskRequestWithIdentifier: backgroundTaskIdentifier)
      UserDefaults.standard.removeObject(forKey: backgroundRetryCountKey)
      let request = BGProcessingTaskRequest(identifier: backgroundTaskIdentifier)
      request.requiresNetworkConnectivity = false
      request.requiresExternalPower = false
      do {
        try BGTaskScheduler.shared.submit(request)
        result(nil)
      } catch {
        result(FlutterError(code: "schedule_failed", message: error.localizedDescription, details: nil))
      }
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  private func runBackgroundImport(_ task: BGProcessingTask) {
    let defaults = UserDefaults.standard
    let currentBuild = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String
    guard
      let currentBuild = currentBuild,
      defaults.string(forKey: backgroundCallbackBuildKey) == currentBuild,
      let handle = defaults.object(forKey: backgroundCallbackKey) as? NSNumber,
      let callback = FlutterCallbackCache.lookupCallbackInformation(handle.int64Value)
    else {
      defaults.removeObject(forKey: backgroundCallbackKey)
      defaults.removeObject(forKey: backgroundCallbackBuildKey)
      task.setTaskCompleted(success: false)
      return
    }

    let engine = FlutterEngine(
      name: "PlurisHaven.BackgroundImport",
      project: nil,
      allowHeadlessExecution: true
    )
    backgroundTaskActive = true
    backgroundEngine = engine
    task.expirationHandler = { [weak self] in
      DispatchQueue.main.async {
        self?.finishBackgroundTask(task, success: false, retry: true)
      }
    }
    guard engine.run(
      withEntrypoint: callback.callbackName,
      libraryURI: callback.callbackLibraryPath
    ) else {
      finishBackgroundTask(task, success: false, retry: true)
      return
    }
    GeneratedPluginRegistrant.register(with: engine)
    let channel = FlutterMethodChannel(
      name: "works.endoftime.plurishaven/background_tasks/worker",
      binaryMessenger: engine.binaryMessenger
    )
    backgroundChannel = channel
    channel.setMethodCallHandler { [weak self] call, readyResult in
      guard self?.backgroundTaskActive == true else {
        readyResult(FlutterError(code: "expired", message: "Background import expired.", details: nil))
        return
      }
      guard call.method == "backgroundReady" else {
        readyResult(FlutterMethodNotImplemented)
        return
      }
      readyResult(nil)
      channel.invokeMethod(
        "runTask",
        arguments: [
          "task": self?.backgroundTaskIdentifier ?? "",
          "inputData": [:],
        ],
        result: { value in
          let completed = value as? Bool
          DispatchQueue.main.async {
            self?.finishBackgroundTask(
              task,
              success: completed == true,
              retry: completed == nil
            )
          }
        }
      )
    }
  }

  private func finishBackgroundTask(_ task: BGTask, success: Bool, retry: Bool = false) {
    guard backgroundTaskActive else { return }
    backgroundTaskActive = false
    task.expirationHandler = nil
    backgroundChannel?.setMethodCallHandler(nil)
    backgroundChannel = nil
    backgroundEngine?.destroyContext()
    backgroundEngine = nil
    if retry {
      rescheduleBackgroundImport()
    } else {
      UserDefaults.standard.removeObject(forKey: backgroundRetryCountKey)
    }
    task.setTaskCompleted(success: success)
  }

  private func rescheduleBackgroundImport() {
    let defaults = UserDefaults.standard
    let retries = defaults.integer(forKey: backgroundRetryCountKey)
    guard retries < 2 else { return }
    let request = BGProcessingTaskRequest(identifier: backgroundTaskIdentifier)
    request.requiresNetworkConnectivity = false
    request.requiresExternalPower = false
    request.earliestBeginDate = Date().addingTimeInterval(TimeInterval(300 * (retries + 1)))
    do {
      try BGTaskScheduler.shared.submit(request)
      defaults.set(retries + 1, forKey: backgroundRetryCountKey)
    } catch {
      NSLog("Pluris Haven: could not reschedule background import")
    }
  }
}

enum PrivateBackupExclusion {
  static func excludeDirectory(_ directory: URL) throws {
    try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    var url = directory
    var values = URLResourceValues()
    values.isExcludedFromBackup = true
    try url.setResourceValues(values)
  }

  static func excludeExistingFile(_ file: URL) throws {
    guard FileManager.default.fileExists(atPath: file.path) else { return }
    var url = file
    var values = URLResourceValues()
    values.isExcludedFromBackup = true
    try url.setResourceValues(values)
  }
}

extension Notification.Name {
  static let plurisHavenScreenCaptureProtectionChanged = Notification.Name(
    "pluris_haven_screen_capture_protection_changed"
  )
}

private final class NativeFileDialogHandler: NSObject, UIDocumentPickerDelegate {
  private enum Operation {
    case opening
    case exporting
    case sharing
  }

  private let presenter: () -> UIViewController?
  private var pendingResult: FlutterResult?
  private var operation: Operation?
  private var maximumBytes = 32 * 1024 * 1024
  private var allowedExtensions = Set<String>()

  init(presenter: @escaping () -> UIViewController?) {
    self.presenter = presenter
  }

  func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    guard pendingResult == nil else {
      result(FlutterError(code: "picker_busy", message: "A file dialog is already open.", details: nil))
      return
    }
    guard let presenter = presenter() else {
      result(FlutterError(code: "no_presenter", message: "No active window can present the file dialog.", details: nil))
      return
    }
    let arguments = call.arguments as? [String: Any]
    switch call.method {
    case "pickFiles":
      let type = arguments?["type"] as? String
      let extensions = arguments?["allowedExtensions"] as? [String] ?? []
      let contentTypes: [UTType]
      if type == "image" {
        contentTypes = [.image]
      } else {
        let resolved = extensions.compactMap { UTType(filenameExtension: $0) }
        contentTypes = resolved.count == extensions.count ? resolved : [.data]
      }
      allowedExtensions = Set(extensions.map { $0.lowercased() })
      maximumBytes = (arguments?["maximumBytes"] as? NSNumber)?.intValue ?? 32 * 1024 * 1024
      guard maximumBytes > 0 else {
        result(FlutterError(code: "invalid_limit", message: "File size limit must be positive.", details: nil))
        return
      }
      try? FileManager.default.removeItem(at: pickedFilesDirectory)
      let picker = UIDocumentPickerViewController(forOpeningContentTypes: contentTypes, asCopy: true)
      picker.allowsMultipleSelection = arguments?["allowMultiple"] as? Bool ?? false
      picker.delegate = self
      pendingResult = result
      operation = .opening
      presenter.present(picker, animated: true)
    case "saveFile":
      guard
        let sourcePath = arguments?["sourcePath"] as? String,
        isOwnedExportSource(sourcePath)
      else {
        result(FlutterError(code: "invalid_save", message: "Missing export source.", details: nil))
        return
      }
      let picker = UIDocumentPickerViewController(
        forExporting: [URL(fileURLWithPath: sourcePath)],
        asCopy: true
      )
      picker.delegate = self
      pendingResult = result
      operation = .exporting
      presenter.present(picker, animated: true)
    case "shareFile":
      guard
        let sourcePath = arguments?["sourcePath"] as? String,
        let fileName = arguments?["fileName"] as? String,
        isOwnedExportSource(sourcePath)
      else {
        result(FlutterError(code: "invalid_share", message: "Missing share source or filename.", details: nil))
        return
      }
      let directory = FileManager.default.temporaryDirectory
        .appendingPathComponent("pluris-haven-avatar-shares", isDirectory: true)
      let safeName = URL(fileURLWithPath: fileName).lastPathComponent
      let destination = directory.appendingPathComponent("\(UUID().uuidString)-\(safeName)")
      do {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        try FileManager.default.copyItem(atPath: sourcePath, toPath: destination.path)
      } catch {
        result(FlutterError(code: "share_failed", message: error.localizedDescription, details: nil))
        return
      }
      pendingResult = result
      operation = .sharing
      let share = UIActivityViewController(activityItems: [destination], applicationActivities: nil)
      share.completionWithItemsHandler = { [weak self] _, completed, _, _ in
        try? FileManager.default.removeItem(at: destination)
        let pending = self?.pendingResult
        self?.pendingResult = nil
        self?.operation = nil
        pending?(completed)
      }
      presenter.present(share, animated: true)
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) {
    let result = pendingResult
    let currentOperation = operation
    pendingResult = nil
    operation = nil
    guard currentOperation == .opening else {
      result?(true)
      return
    }
    do {
      for url in urls where !allowedExtensions.isEmpty {
        let fileExtension = url.pathExtension.lowercased()
        guard allowedExtensions.contains(fileExtension) else {
          throw NSError(
            domain: "PlurisHavenImport",
            code: 3,
            userInfo: [NSLocalizedDescriptionKey: "Selected file type is not supported."]
          )
        }
      }
      let files = try urls.map(copySelectionToTemporaryDirectory)
      result?(files)
    } catch let error as NSError {
      let code: String
      if error.domain == "PlurisHavenImport" && error.code == 1 {
        code = "pick_too_large"
      } else if error.domain == "PlurisHavenImport" && error.code == 3 {
        code = "pick_unsupported_type"
      } else {
        code = "pick_failed"
      }
      result?(FlutterError(code: code, message: error.localizedDescription, details: nil))
    }
  }

  func documentPickerWasCancelled(_ controller: UIDocumentPickerViewController) {
    let result = pendingResult
    let currentOperation = operation
    pendingResult = nil
    operation = nil
    result?(currentOperation == .exporting ? false : nil)
  }

  private func copySelectionToTemporaryDirectory(_ source: URL) throws -> [String: Any] {
    let accessed = source.startAccessingSecurityScopedResource()
    defer {
      if accessed { source.stopAccessingSecurityScopedResource() }
    }
    let directory = pickedFilesDirectory
    try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    let destination = directory.appendingPathComponent(
      "\(UUID().uuidString)-\(source.lastPathComponent)"
    )
    let sourceValues = try source.resourceValues(forKeys: [.fileSizeKey])
    if let declaredSize = sourceValues.fileSize, declaredSize > maximumBytes {
      throw NSError(
        domain: "PlurisHavenImport",
        code: 1,
        userInfo: [NSLocalizedDescriptionKey: "Selected file exceeds the size limit."]
      )
    }
    guard
      let input = InputStream(url: source),
      let output = OutputStream(url: destination, append: false)
    else {
      throw NSError(
        domain: "PlurisHavenImport",
        code: 2,
        userInfo: [NSLocalizedDescriptionKey: "Could not open the selected file."]
      )
    }
    input.open()
    output.open()
    defer {
      input.close()
      output.close()
    }
    var buffer = [UInt8](repeating: 0, count: 64 * 1024)
    var copied = 0
    do {
      while true {
        let read = input.read(&buffer, maxLength: buffer.count)
        if read < 0 { throw input.streamError ?? CocoaError(.fileReadUnknown) }
        if read == 0 { break }
        if copied > maximumBytes - read {
          throw NSError(
            domain: "PlurisHavenImport",
            code: 1,
            userInfo: [NSLocalizedDescriptionKey: "Selected file exceeds the size limit."]
          )
        }
        var written = 0
        while written < read {
          let count = buffer.withUnsafeBufferPointer { pointer in
            output.write(pointer.baseAddress!.advanced(by: written), maxLength: read - written)
          }
          if count <= 0 { throw output.streamError ?? CocoaError(.fileWriteUnknown) }
          written += count
        }
        copied += read
      }
    } catch {
      try? FileManager.default.removeItem(at: destination)
      throw error
    }
    let values = try destination.resourceValues(forKeys: [.fileSizeKey])
    return [
      "name": source.lastPathComponent,
      "path": destination.path,
      "size": values.fileSize ?? 0,
    ]
  }

  private var pickedFilesDirectory: URL {
    FileManager.default.temporaryDirectory
      .appendingPathComponent("pluris-haven-picked-files", isDirectory: true)
  }

  private func isOwnedExportSource(_ path: String) -> Bool {
    let source = URL(fileURLWithPath: path).resolvingSymlinksInPath()
    let temporaryDirectory = FileManager.default.temporaryDirectory
      .resolvingSymlinksInPath()
    let parent = source.deletingLastPathComponent()
    guard
      source.path.hasPrefix(temporaryDirectory.path + "/"),
      parent.lastPathComponent.hasPrefix("pluris-haven-export-"),
      FileManager.default.fileExists(atPath: source.path)
    else { return false }
    let values = try? source.resourceValues(forKeys: [.isRegularFileKey])
    return values?.isRegularFile == true
  }
}
