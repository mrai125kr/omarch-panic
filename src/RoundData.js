.pragma library

var rounds = [
  { name: "Jason Fried", handle: "@jasonfried", organization: "37signals", bio: "Cofounder and CEO of 37signals, the company behind Basecamp and HEY.", seconds: 180, primaryEnemies: 2, sparks: 1, redirectRate: 0.16, trailBias: 0.08, speedRamp: 0.22, portrait: "jason-fried.png" },
  { name: "Patrick Collison", handle: "@patrickc", organization: "Stripe", bio: "Cofounder and CEO of Stripe, building economic infrastructure for the internet.", seconds: 180, primaryEnemies: 2, sparks: 1, redirectRate: 0.18, trailBias: 0.08, speedRamp: 0.23, portrait: "patrick-collison.png" },
  { name: "Drew Houston", handle: "@drewhouston", organization: "Dropbox", bio: "Cofounder and CEO of Dropbox, making files easy to access across computers.", seconds: 180, primaryEnemies: 2, sparks: 1, redirectRate: 0.20, trailBias: 0.10, speedRamp: 0.24, portrait: "drew-houston.png" },
  { name: "Jack Dorsey", handle: "@jack", organization: "Block", bio: "Cofounder and Block Head of Block, building tools for commerce and finance.", seconds: 180, primaryEnemies: 2, sparks: 1, redirectRate: 0.21, trailBias: 0.12, speedRamp: 0.26, portrait: "jack-dorsey.png" },
  { name: "Brendan Iribe", handle: "@brendaniribe", organization: "Sesame", bio: "Cofounder of Sesame, building ambient intelligence for everyday life.", seconds: 180, primaryEnemies: 2, sparks: 1, redirectRate: 0.22, trailBias: 0.14, speedRamp: 0.28, portrait: "brendan-iribe.png" },
  { name: "Matthew Prince", handle: "@eastdakota", organization: "Cloudflare", bio: "Cofounder and CEO of Cloudflare, helping build a better, safer internet.", seconds: 180, primaryEnemies: 2, sparks: 2, redirectRate: 0.23, trailBias: 0.16, speedRamp: 0.30, portrait: "matthew-prince.png" },
  { name: "Michael Dell", handle: "@MichaelDell", organization: "Dell Technologies", bio: "Founder, chairman, and CEO of Dell Technologies, expanding human potential through technology.", seconds: 180, primaryEnemies: 2, sparks: 2, redirectRate: 0.24, trailBias: 0.18, speedRamp: 0.31, portrait: "michael-dell.png" },
  { name: "Tobi Lütke", handle: "@tobi", organization: "Shopify", bio: "Cofounder and CEO of Shopify, building tools that make commerce better for everyone.", seconds: 180, primaryEnemies: 2, sparks: 2, redirectRate: 0.26, trailBias: 0.21, speedRamp: 0.32, portrait: "tobi-lutke.png" },
  { name: "Peter Steinberger", handle: "@steipete", organization: "OpenClaw", bio: "Creator of OpenClaw, an open-source personal AI assistant born from a weekend project.", seconds: 180, primaryEnemies: 2, sparks: 2, redirectRate: 0.28, trailBias: 0.25, speedRamp: 0.34, portrait: "peter-steinberger.png" },
  { name: "DHH", handle: "@dhh", organization: "Omarchy / 37signals", bio: "Creator of Ruby on Rails and Omarchy, and co-owner of 37signals.", seconds: 180, primaryEnemies: 2, sparks: 2, redirectRate: 0.30, trailBias: 0.30, speedRamp: 0.35, portrait: "dhh.png" }
]

var minorEnemyCounts = [2, 2, 2, 3, 3, 3, 3, 4, 4, 4]
var bossProfiles = ["aimed", "spread", "cross", "homing", "spread-slow",
  "x-burst", "spawn-aimed", "cross-aimed", "x-homing", "rotation"]
var bossSpeeds = [7.0, 7.3, 7.6, 7.9, 8.2, 8.5, 8.8, 9.1, 9.4, 9.7]
var minorSpeeds = [7.8, 8.0, 8.2, 8.4, 8.6, 8.8, 9.0, 9.2, 9.4, 9.6]
var attackIntervals = [4200, 4000, 3800, 3600, 3400, 3200, 3000, 2800, 2500, 2200]

for (var index = 0; index < rounds.length; index++) {
  rounds[index].minorEnemies = minorEnemyCounts[index]
  rounds[index].bossProfile = bossProfiles[index]
  rounds[index].bossSpeed = bossSpeeds[index]
  rounds[index].minorSpeed = minorSpeeds[index]
  rounds[index].attackIntervalMs = attackIntervals[index]
  rounds[index].itemIntervalMs = 15000
}

function clone(value) { return JSON.parse(JSON.stringify(value)) }
function count() { return rounds.length }
function at(index) { return index >= 0 && index < rounds.length ? clone(rounds[index]) : null }
function isValid(round) {
  return !!round && typeof round.name === "string" && /^@/.test(round.handle)
    && typeof round.bio === "string" && round.bio.length > 0
    && round.seconds > 0 && round.primaryEnemies > 0 && round.speedRamp <= 0.35
    && round.minorEnemies > 0
    && typeof round.bossProfile === "string" && round.bossProfile.length > 0
    && round.bossSpeed > 0 && round.minorSpeed > 0
    && round.attackIntervalMs > 0 && round.itemIntervalMs > 0
}
