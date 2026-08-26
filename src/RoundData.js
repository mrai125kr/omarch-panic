.pragma library

var rounds = [
  { name: "Jason Fried", handle: "@jasonfried", organization: "37signals", bio: "Cofounder and CEO of 37signals, the company behind Basecamp and HEY.", seconds: 82, primaryEnemies: 2, sparks: 1, redirectRate: 0.16, trailBias: 0.08, speedRamp: 0.22, portrait: "jason-fried.png" },
  { name: "Patrick Collison", handle: "@patrickc", organization: "Stripe", bio: "Cofounder and CEO of Stripe, building economic infrastructure for the internet.", seconds: 80, primaryEnemies: 2, sparks: 1, redirectRate: 0.18, trailBias: 0.08, speedRamp: 0.23, portrait: "patrick-collison.png" },
  { name: "Drew Houston", handle: "@drewhouston", organization: "Dropbox", bio: "Cofounder and CEO of Dropbox, making files easy to access across computers.", seconds: 78, primaryEnemies: 2, sparks: 1, redirectRate: 0.20, trailBias: 0.10, speedRamp: 0.24, portrait: "drew-houston.png" },
  { name: "Jack Dorsey", handle: "@jack", organization: "Block", bio: "Cofounder and Block Head of Block, building tools for commerce and finance.", seconds: 76, primaryEnemies: 2, sparks: 1, redirectRate: 0.21, trailBias: 0.12, speedRamp: 0.26, portrait: "jack-dorsey.png" },
  { name: "Brendan Iribe", handle: "@brendaniribe", organization: "Sesame", bio: "Cofounder of Sesame, building ambient intelligence for everyday life.", seconds: 74, primaryEnemies: 2, sparks: 1, redirectRate: 0.22, trailBias: 0.14, speedRamp: 0.28, portrait: "brendan-iribe.png" },
  { name: "Matthew Prince", handle: "@eastdakota", organization: "Cloudflare", bio: "Cofounder and CEO of Cloudflare, helping build a better, safer internet.", seconds: 72, primaryEnemies: 2, sparks: 2, redirectRate: 0.23, trailBias: 0.16, speedRamp: 0.30, portrait: "matthew-prince.png" },
  { name: "Michael Dell", handle: "@MichaelDell", organization: "Dell Technologies", bio: "Founder, chairman, and CEO of Dell Technologies, expanding human potential through technology.", seconds: 70, primaryEnemies: 2, sparks: 2, redirectRate: 0.24, trailBias: 0.18, speedRamp: 0.31, portrait: "michael-dell.png" },
  { name: "Tobi Lütke", handle: "@tobi", organization: "Shopify", bio: "Cofounder and CEO of Shopify, building tools that make commerce better for everyone.", seconds: 68, primaryEnemies: 2, sparks: 2, redirectRate: 0.26, trailBias: 0.21, speedRamp: 0.32, portrait: "tobi-lutke.png" },
  { name: "Peter Steinberger", handle: "@steipete", organization: "OpenClaw", bio: "Creator of OpenClaw, an open-source personal AI assistant born from a weekend project.", seconds: 66, primaryEnemies: 2, sparks: 2, redirectRate: 0.28, trailBias: 0.25, speedRamp: 0.34, portrait: "peter-steinberger.png" },
  { name: "DHH", handle: "@dhh", organization: "Omarchy / 37signals", bio: "Creator of Ruby on Rails and Omarchy, and co-owner of 37signals.", seconds: 65, primaryEnemies: 2, sparks: 2, redirectRate: 0.30, trailBias: 0.30, speedRamp: 0.35, portrait: "dhh.png" }
]

function clone(value) { return JSON.parse(JSON.stringify(value)) }
function count() { return rounds.length }
function at(index) { return index >= 0 && index < rounds.length ? clone(rounds[index]) : null }
function isValid(round) {
  return !!round && typeof round.name === "string" && /^@/.test(round.handle)
    && typeof round.bio === "string" && round.bio.length > 0
    && round.seconds > 0 && round.primaryEnemies > 0 && round.speedRamp <= 0.35
}
