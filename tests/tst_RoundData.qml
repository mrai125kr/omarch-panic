import QtQuick
import QtTest
import "../src/RoundData.js" as RoundData

TestCase {
  name: "RoundData"

  function test_contract() {
    compare(RoundData.count(), 10)
    compare(RoundData.at(0).name, "Jason Fried")
    compare(RoundData.at(0).seconds, 90)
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

  function test_out_of_range() {
    compare(RoundData.at(-1), null)
    compare(RoundData.at(10), null)
  }
}
