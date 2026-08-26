import QtQuick
import QtTest
import "../src/RoundData.js" as RoundData

TestCase {
  name: "RoundData"

  function test_contract() {
    compare(RoundData.count(), 10)
    compare(RoundData.at(0).name, "Jason Fried")
    compare(RoundData.at(0).seconds, 82)
    compare(RoundData.at(9).name, "DHH")
    compare(RoundData.at(9).seconds, 65)
  }

  function test_identity_and_difficulty() {
    const expectedHandles = ["@jasonfried", "@patrickc", "@drewhouston", "@jack",
      "@brendaniribe", "@eastdakota", "@MichaelDell", "@tobi", "@steipete", "@dhh"]
    for (let index = 0; index < RoundData.count(); index++) {
      const round = RoundData.at(index)
      compare(round.handle, expectedHandles[index])
      verify(RoundData.isValid(round))
      verify(round.speedRamp >= 0 && round.speedRamp <= 0.35)
      if (index > 0) verify(round.seconds < RoundData.at(index - 1).seconds)
    }
  }

  function test_exact_patron_biographies_are_stable_and_copied() {
    const expectedBios = [
      "Cofounder and CEO of 37signals, the company behind Basecamp and HEY.",
      "Cofounder and CEO of Stripe, building economic infrastructure for the internet.",
      "Cofounder and CEO of Dropbox, making files easy to access across computers.",
      "Cofounder and Block Head of Block, building tools for commerce and finance.",
      "Cofounder of Sesame, building ambient intelligence for everyday life.",
      "Cofounder and CEO of Cloudflare, helping build a better, safer internet.",
      "Founder, chairman, and CEO of Dell Technologies, expanding human potential through technology.",
      "Cofounder and CEO of Shopify, building tools that make commerce better for everyone.",
      "Creator of OpenClaw, an open-source personal AI assistant born from a weekend project.",
      "Creator of Ruby on Rails and Omarchy, and co-owner of 37signals."
    ]
    for (let index = 0; index < expectedBios.length; index++) {
      const firstCopy = RoundData.at(index)
      compare(firstCopy.bio, expectedBios[index])
      verify(RoundData.isValid(firstCopy))
      firstCopy.bio = "changed by caller"
      compare(RoundData.at(index).bio, expectedBios[index])
    }
  }

  function test_validation_rejects_missing_or_empty_biography() {
    const missing = RoundData.at(0)
    delete missing.bio
    verify(!RoundData.isValid(missing))
    const empty = RoundData.at(0)
    empty.bio = ""
    verify(!RoundData.isValid(empty))
  }

  function test_playtest_difficulty_curve() {
    const expectedSeconds = [82, 80, 78, 76, 74, 72, 70, 68, 66, 65]
    const expectedPrimary = [2, 2, 2, 2, 2, 2, 2, 2, 2, 2]
    const expectedSparks = [1, 1, 1, 1, 1, 2, 2, 2, 2, 2]
    const expectedRedirect = [0.16, 0.18, 0.20, 0.21, 0.22, 0.23, 0.24, 0.26, 0.28, 0.30]
    const expectedTrailBias = [0.08, 0.08, 0.10, 0.12, 0.14, 0.16, 0.18, 0.21, 0.25, 0.30]
    const expectedRamp = [0.22, 0.23, 0.24, 0.26, 0.28, 0.30, 0.31, 0.32, 0.34, 0.35]
    for (let index = 0; index < RoundData.count(); index++) {
      const round = RoundData.at(index)
      compare(round.seconds, expectedSeconds[index])
      compare(round.primaryEnemies, expectedPrimary[index])
      compare(round.sparks, expectedSparks[index])
      compare(round.redirectRate, expectedRedirect[index])
      compare(round.trailBias, expectedTrailBias[index])
      compare(round.speedRamp, expectedRamp[index])
      verify(round.primaryEnemies <= 2)
      verify(round.sparks <= 2)
      verify(round.speedRamp <= 0.35)
    }
  }

  function test_out_of_range() {
    compare(RoundData.at(-1), null)
    compare(RoundData.at(10), null)
  }
}
