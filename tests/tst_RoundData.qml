import QtQuick
import QtTest
import "../src/RoundData.js" as RoundData

TestCase {
  name: "RoundData"

  function test_contract() {
    compare(RoundData.count(), 10)
    compare(RoundData.at(0).name, "Jason Fried")
    compare(RoundData.at(0).seconds, 180)
    compare(RoundData.at(9).name, "DHH")
    compare(RoundData.at(9).seconds, 180)
  }

  function test_identity() {
    const expectedHandles = ["@jasonfried", "@patrickc", "@drewhouston", "@jack",
      "@brendaniribe", "@eastdakota", "@MichaelDell", "@tobi", "@steipete", "@dhh"]
    for (let index = 0; index < RoundData.count(); index++) {
      const round = RoundData.at(index)
      compare(round.handle, expectedHandles[index])
      verify(RoundData.isValid(round))
    }
  }

  function test_gals_panic_stage_contract() {
    const expectedMinors = [2, 2, 2, 3, 3, 3, 3, 4, 4, 4]
    const expectedProfiles = ["aimed", "spread", "cross", "homing", "spread-slow",
      "x-burst", "spawn-aimed", "cross-aimed", "x-homing", "rotation"]
    for (let index = 0; index < RoundData.count(); index++) {
      const round = RoundData.at(index)
      compare(round.seconds, 180)
      compare(round.minorEnemies, expectedMinors[index])
      compare(round.bossProfile, expectedProfiles[index])
      verify(round.bossSpeed > 0)
      verify(round.minorSpeed > 0)
      verify(round.attackIntervalMs >= 2200)
      compare(round.itemIntervalMs, 15000)
      verify(round.redirectRate > 0)
      verify(round.trailBias > 0)
      compare(typeof round.primaryEnemies, "undefined")
      compare(typeof round.sparks, "undefined")
      verify(RoundData.isValid(round))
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

  function test_validation_requires_gals_panic_fields() {
    const fields = ["minorEnemies", "bossProfile", "bossSpeed", "minorSpeed",
      "attackIntervalMs", "itemIntervalMs", "redirectRate", "trailBias"]
    for (let index = 0; index < fields.length; index++) {
      const incomplete = RoundData.at(0)
      delete incomplete[fields[index]]
      verify(!RoundData.isValid(incomplete))
    }
  }

  function test_out_of_range() {
    compare(RoundData.at(-1), null)
    compare(RoundData.at(10), null)
  }
}
