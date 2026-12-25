import Flutter
import HealthKit
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate {
  // muslimtracker:// links (assistant proposals, and the Shortcuts
  // bank-message automation) arrive here and are handed to Dart on the
  // same channel Android uses for shared text. A link only proposes;
  // the app shows it for confirmation and never writes by itself.
  private var shareChannel: FlutterMethodChannel?
  private var pendingLink: String?
  private let healthStore = HKHealthStore()

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    // Show prayer / azkar reminders while the app is open (flutter_local_notifications)
    UNUserNotificationCenter.current().delegate = self as UNUserNotificationCenterDelegate
    GeneratedPluginRegistrant.register(with: self)
    if let controller = window?.rootViewController as? FlutterViewController {
      let channel = FlutterMethodChannel(
        name: "muslim_leader/share", binaryMessenger: controller.binaryMessenger)
      shareChannel = channel
      channel.setMethodCallHandler { [weak self] call, result in
        if call.method == "initialSharedText" {
          result(self?.pendingLink)
          self?.pendingLink = nil
        } else {
          result(FlutterMethodNotImplemented)
        }
      }
      // Health reading (muslim_leader/health): contract in
      // lib/services/platform_health_source.dart. HealthKit is a system
      // framework, so no dependency is needed — but it does need the
      // HealthKit capability/entitlement in Xcode, which changes signing.
      // Until that is added and KorrastiHealthKitEntitled is flipped to
      // true in Info.plist, this reports notWired and never touches
      // HKHealthStore. See docs/health-native-reading.md.
      let health = FlutterMethodChannel(
        name: "muslim_leader/health", binaryMessenger: controller.binaryMessenger)
      health.setMethodCallHandler { [weak self] call, result in
        guard let self = self else {
          result(FlutterError(code: "unavailable", message: nil, details: nil))
          return
        }
        switch call.method {
        case "availability":
          result(self.healthAvailability())
        case "requestPermission":
          self.requestHealthPermission(result)
        case "readToday":
          self.readHealthToday(call, result)
        default:
          result(FlutterMethodNotImplemented)
        }
      }
    }
    if let url = launchOptions?[.url] as? URL {
      pendingLink = url.absoluteString
    }
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  override func application(
    _ app: UIApplication, open url: URL,
    options: [UIApplication.OpenURLOptionsKey: Any] = [:]
  ) -> Bool {
    if let channel = shareChannel {
      channel.invokeMethod("sharedText", arguments: url.absoluteString)
    } else {
      pendingLink = url.absoluteString
    }
    return true
  }

  // MARK: - HealthKit (gated on the entitlement flag, see above)

  private var healthEntitled: Bool {
    Bundle.main.object(forInfoDictionaryKey: "KorrastiHealthKitEntitled") as? Bool ?? false
  }

  private func healthAvailability() -> String {
    if !healthEntitled { return "notWired" }
    if !HKHealthStore.isHealthDataAvailable() { return "notSupported" }
    return "available"
  }

  private var healthReadTypes: Set<HKObjectType> {
    var types: Set<HKObjectType> = []
    if let steps = HKObjectType.quantityType(forIdentifier: .stepCount) {
      types.insert(steps)
    }
    if let exercise = HKObjectType.quantityType(forIdentifier: .appleExerciseTime) {
      types.insert(exercise)
    }
    if let sleep = HKObjectType.categoryType(forIdentifier: .sleepAnalysis) {
      types.insert(sleep)
    }
    return types
  }

  private func requestHealthPermission(_ result: @escaping FlutterResult) {
    guard healthAvailability() == "available" else {
      result(false)
      return
    }
    // Read-only: toShare is empty, we never write to HealthKit. iOS does
    // not reveal read denial; success only means the sheet was answered.
    healthStore.requestAuthorization(toShare: [], read: healthReadTypes) { success, _ in
      DispatchQueue.main.async { result(success) }
    }
  }

  private func readHealthToday(_ call: FlutterMethodCall, _ result: @escaping FlutterResult) {
    guard healthAvailability() == "available" else {
      result(FlutterError(code: "not_wired", message: "HealthKit not entitled yet", details: nil))
      return
    }
    let args = call.arguments as? [String: Any] ?? [:]
    let startMs = (args["startMs"] as? NSNumber)?.doubleValue ?? 0
    let endMs = (args["endMs"] as? NSNumber)?.doubleValue ?? 0
    let start = Date(timeIntervalSince1970: startMs / 1000)
    let end = Date(timeIntervalSince1970: endMs / 1000)

    var values: [String: Any] = [
      "steps": NSNull(), "sleepMinutes": NSNull(), "exerciseMinutes": NSNull(),
    ]
    let group = DispatchGroup()
    let lock = NSLock()
    func set(_ key: String, _ value: Int?) {
      lock.lock()
      values[key] = value ?? NSNull()
      lock.unlock()
    }

    // Steps and exercise: cumulative sums inside today's window.
    let sums: [(HKQuantityTypeIdentifier, HKUnit, String)] = [
      (.stepCount, HKUnit.count(), "steps"),
      (.appleExerciseTime, HKUnit.minute(), "exerciseMinutes"),
    ]
    for (identifier, unit, key) in sums {
      guard let type = HKObjectType.quantityType(forIdentifier: identifier) else { continue }
      group.enter()
      let predicate = HKQuery.predicateForSamples(
        withStart: start, end: end, options: .strictStartDate)
      let query = HKStatisticsQuery(
        quantityType: type, quantitySamplePredicate: predicate, options: .cumulativeSum
      ) { _, statistics, _ in
        if let sum = statistics?.sumQuantity() {
          set(key, Int(sum.doubleValue(for: unit).rounded()))
        }
        group.leave()
      }
      healthStore.execute(query)
    }

    // Sleep: asleep samples that ended inside today's window (last night),
    // looked back 12h so a night starting yesterday evening still counts.
    if let sleepType = HKObjectType.categoryType(forIdentifier: .sleepAnalysis) {
      group.enter()
      let predicate = HKQuery.predicateForSamples(
        withStart: start.addingTimeInterval(-12 * 3600), end: end, options: [])
      let query = HKSampleQuery(
        sampleType: sleepType, predicate: predicate,
        limit: HKObjectQueryNoLimit, sortDescriptors: nil
      ) { _, samples, _ in
        let asleepValues: Set<Int> = [
          HKCategoryValueSleepAnalysis.asleepUnspecified.rawValue,
          HKCategoryValueSleepAnalysis.asleepCore.rawValue,
          HKCategoryValueSleepAnalysis.asleepDeep.rawValue,
          HKCategoryValueSleepAnalysis.asleepREM.rawValue,
        ]
        var seconds = 0.0
        var found = false
        for sample in samples ?? [] {
          guard let category = sample as? HKCategorySample,
            asleepValues.contains(category.value),
            category.endDate > start
          else { continue }
          found = true
          seconds += category.endDate.timeIntervalSince(
            max(category.startDate, start.addingTimeInterval(-12 * 3600)))
        }
        if found {
          set("sleepMinutes", Int((seconds / 60).rounded()))
        }
        group.leave()
      }
      healthStore.execute(query)
    }

    group.notify(queue: .main) { result(values) }
  }
}
