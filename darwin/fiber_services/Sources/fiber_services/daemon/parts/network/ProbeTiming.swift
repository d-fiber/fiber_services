import Foundation

struct ProbeTiming {
  static let standard = ProbeTiming(
    pathSettling: 1,
    foregroundAge: 30,
    firstRetry: 1,
    longestRetry: 600,
    pathWait: 3
  )

  let pathSettling: TimeInterval
  let foregroundAge: TimeInterval
  let firstRetry: TimeInterval
  let longestRetry: TimeInterval
  let pathWait: TimeInterval
}
