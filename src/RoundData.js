.pragma library

var rounds = [
  { name: "Jason Fried", handle: "@jasonfried", organization: "37signals", seconds: 90, primaryEnemies: 1, sparks: 0, redirectRate: 0.10, trailBias: 0.00, speedRamp: 0.20, portrait: "jason-fried.png" },
  { name: "Patrick Collison", handle: "@patrickc", organization: "Stripe", seconds: 87, primaryEnemies: 1, sparks: 1, redirectRate: 0.12, trailBias: 0.00, speedRamp: 0.22, portrait: "patrick-collison.png" },
  { name: "Drew Houston", handle: "@drewhouston", organization: "Dropbox", seconds: 84, primaryEnemies: 1, sparks: 1, redirectRate: 0.18, trailBias: 0.00, speedRamp: 0.24, portrait: "drew-houston.png" },
  { name: "Jack Dorsey", handle: "@jack", organization: "Block", seconds: 81, primaryEnemies: 2, sparks: 1, redirectRate: 0.18, trailBias: 0.00, speedRamp: 0.26, portrait: "jack-dorsey.png" },
  { name: "Brendan Iribe", handle: "@brendaniribe", organization: "Sesame", seconds: 78, primaryEnemies: 2, sparks: 1, redirectRate: 0.20, trailBias: 0.00, speedRamp: 0.28, portrait: "brendan-iribe.png" },
  { name: "Matthew Prince", handle: "@eastdakota", organization: "Cloudflare", seconds: 75, primaryEnemies: 2, sparks: 2, redirectRate: 0.22, trailBias: 0.00, speedRamp: 0.30, portrait: "matthew-prince.png" },
  { name: "Michael Dell", handle: "@MichaelDell", organization: "Dell Technologies", seconds: 72, primaryEnemies: 2, sparks: 2, redirectRate: 0.24, trailBias: 0.08, speedRamp: 0.31, portrait: "michael-dell.png" },
  { name: "Tobi Lütke", handle: "@tobi", organization: "Shopify", seconds: 69, primaryEnemies: 2, sparks: 2, redirectRate: 0.26, trailBias: 0.18, speedRamp: 0.32, portrait: "tobi-lutke.png" },
  { name: "Peter Steinberger", handle: "@steipete", organization: "OpenClaw", seconds: 67, primaryEnemies: 2, sparks: 2, redirectRate: 0.28, trailBias: 0.24, speedRamp: 0.34, portrait: "peter-steinberger.png" },
  { name: "DHH", handle: "@dhh", organization: "Omarchy / 37signals", seconds: 65, primaryEnemies: 2, sparks: 2, redirectRate: 0.30, trailBias: 0.30, speedRamp: 0.35, portrait: "dhh.png" }
]

function clone(value) { return JSON.parse(JSON.stringify(value)) }
function count() { return rounds.length }
function at(index) { return index >= 0 && index < rounds.length ? clone(rounds[index]) : null }
function isValid(round) {
  return !!round && typeof round.name === "string" && /^@/.test(round.handle)
    && round.seconds > 0 && round.primaryEnemies > 0 && round.speedRamp <= 0.35
}
