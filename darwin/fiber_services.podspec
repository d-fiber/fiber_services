Pod::Spec.new do |s|
  s.name             = 'fiber_services'
  s.version          = '0.1.0'
  s.summary          = 'Network, battery, storage, memory, window, audio and device state for provider.'
  s.description      = <<-DESC
Reads the network, the battery, the storage, the memory, the region, the app
and the hardware on iOS and macOS; the thermal state, the audio volume, the
data saver, the HDR support, the peripherals and the access on iOS; the
window and the processor on macOS; reports their changes, the shakes, the
clock changes and the power events to provider, through a Pigeon bridge.
                       DESC
  s.homepage         = 'https://github.com/d-fiber/fiber_services'
  s.license          = { :file => '../LICENSE' }
  s.author           = { 'Fiber' => 'https://github.com/d-fiber' }
  s.source           = { :path => '.' }
  s.source_files     = 'fiber_services/Sources/fiber_services/**/*.swift'
  s.resource_bundles = { 'fiber_services_privacy' => ['fiber_services/Sources/fiber_services/PrivacyInfo.xcprivacy'] }

  s.ios.dependency 'Flutter'
  s.osx.dependency 'FlutterMacOS'
  s.ios.deployment_target = '13.0'
  s.osx.deployment_target = '10.15'
  s.ios.frameworks = 'Network', 'UIKit', 'AVFoundation', 'CoreMotion', 'GameController',
                     'UserNotifications', 'LocalAuthentication', 'CoreHaptics', 'BackgroundTasks'
  s.osx.frameworks = 'Network', 'IOKit', 'AppKit'

  s.pod_target_xcconfig = { 'DEFINES_MODULE' => 'YES', 'EXCLUDED_ARCHS[sdk=iphonesimulator*]' => 'i386' }
  s.swift_version = '5.0'
end
