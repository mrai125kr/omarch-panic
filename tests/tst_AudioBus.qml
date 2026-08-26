import QtQuick
import QtTest
import "../src"

TestCase {
  name: "AudioBus"

  Component {
    id: subject
    AudioBus { controller: null }
  }

  function test_repeated_movement_cue_is_quiet_and_throttled() {
    const audio = createTemporaryObject(subject, this)
    verify(audio !== null)
    verify(audio.moveCue.volume <= 0.08)
    verify(audio.movementCueMinimumInterval >= 120)
  }
}
