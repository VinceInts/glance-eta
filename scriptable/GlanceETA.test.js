// Runs the widget script in Node against stand-ins for Scriptable's built-ins.
// Run with: node --test scriptable/*.test.js
const test = require("node:test")
const assert = require("node:assert/strict")
const fs = require("node:fs")
const path = require("node:path")

const source = fs.readFileSync(path.join(__dirname, "GlanceETA.js"), "utf8")
const AsyncFunction = (async () => {}).constructor
const work = { name: "Work", address: "1 Main St", lat: 3, lon: 4 }

/**
 * `answers` are replies to each prompt in turn: a button label, null to cancel,
 * text to type, or a Date for the time picker.
 */
async function run({ family = null, disk = {}, keychain = { "glance-eta.tomtom-key": "k&1" }, drive = 1860,
                     status = 200, location = { latitude: 1, longitude: 2 }, answers = [], results } = {}) {
  const prompts = [], urls = []
  let widget, previews = 0

  class Alert {
    actions = []
    addAction(label) { this.actions.push(label) }
    addCancelAction() {}
    addTextField() { this.field = true }
    addSecureTextField() { this.field = true }
    textFieldValue() { return this.typed }
    async presentAlert() {
      prompts.push(this)
      if (this.actions[0] === "OK") return 0
      assert.ok(answers.length, `Unexpected prompt: ${this.title}`)
      const answer = answers.shift()
      if (answer === null) return -1
      if (this.field) { this.typed = answer; return 0 }
      const index = this.actions.indexOf(answer)
      assert.notEqual(index, -1, `"${answer}" not in ${this.actions}`)
      return index
    }
    presentSheet() {
      assert.ok(!this.field, "Sheets can't have text fields")
      return this.presentAlert()
    }
  }
  class ListWidget {
    lines = []
    addText(text) {
      assert.equal(typeof text, "string")
      const line = { text, centerAlignText() {} }
      this.lines.push(line)
      return line
    }
    addSpacer() {}
    async presentSmall() { previews++ }
  }
  class Request {
    constructor(url) { this.url = url; urls.push(url) }
    async loadString() {
      this.response = { statusCode: status }
      if (status !== 200) return "<html>"
      return JSON.stringify(this.url.includes("/search/")
        ? { results: results ?? [{ poi: { name: "Gym" }, address: { freeformAddress: "9 Oak Ave" }, position: { lat: 5, lon: 6 } }] }
        : { routes: [{ summary: { travelTimeInSeconds: drive } }] })
    }
  }
  const globals = {
    Alert, ListWidget, Request,
    FileManager: { local: () => ({
      documentsDirectory: () => "/docs",
      joinPath: (a, b) => `${a}/${b}`,
      readString: p => { if (!(p in disk)) throw new Error("missing"); return disk[p] },
      writeString: (p, text) => { disk[p] = text },
    }) },
    Keychain: { contains: k => k in keychain, get: k => keychain[k], set: (k, v) => { keychain[k] = v } },
    Location: {
      setAccuracyToHundredMeters() {},
      current: async () => { if (!location) throw new Error("denied"); return location },
    },
    DatePicker: class { async pickTime() { return answers.shift() } },
    DateFormatter: class {
      useNoDateStyle() {}
      useShortTimeStyle() {}
      string(d) { return `${d.getHours()}:${String(d.getMinutes()).padStart(2, "0")}` }
    },
    Font: new Proxy({}, { get: () => () => ({}) }),
    Script: { name: () => "Glance ETA", setWidget: w => { widget = w }, complete() {} },
    config: { runsInWidget: family !== null, widgetFamily: family },
  }
  await new AsyncFunction(...Object.keys(globals), source)(...Object.values(globals))
  assert.deepEqual(answers, [], "Some answers were never asked for")
  const saved = disk["/docs/glance-eta.json"]
  return { widget, text: widget?.lines.map(l => l.text).join(" | "), prompts, urls, previews, keychain, disk,
           state: saved && JSON.parse(saved) }
}

const diskWith = state => ({ "/docs/glance-eta.json": JSON.stringify(state) })

test("widget asks for setup before first use", async () => {
  const { text, urls } = await run({ family: "small", keychain: {} })
  assert.match(text, /Tap to set up/)
  assert.equal(urls.length, 0)
})

test("first run: key, search, pick, then shows the ETA", async () => {
  const { prompts, state, keychain, urls } = await run({
    keychain: {}, answers: [" my-key ", "gym & spa", "Gym, 9 Oak Ave", null],
  })
  assert.equal(keychain["glance-eta.tomtom-key"], "my-key")
  assert.equal(state.destination.name, "Gym")
  assert.equal(prompts.at(-1).title, "Gym: 31 min")
  assert.match(urls[0], /search\/gym%20%26%20spa\.json\?limit=6&lat=1&lon=2&key=my-key$/)
  assert.match(urls[1], /calculateRoute\/1,2:5,6\/json\?traffic=true&travelMode=car&key=my-key$/)
})

test("cancelling setup leaves nothing half-configured", async () => {
  const { state, text } = await run({ keychain: {}, answers: [null] })
  assert.equal(state, undefined)
  assert.match(text, /Tap to set up/)
})

test("small widget shows drive, leave-by and trend, and opens the script", async () => {
  const now = Date.now()
  const arriveBy = now + 2 * 3600000
  const { widget, text, urls } = await run({
    family: "small",
    disk: diskWith({ destination: work, arriveBy, bufferMinutes: 5, samples: [{ at: now - 600000, seconds: 1500 }] }),
  })
  const leave = new Date(arriveBy - 1860000 - 300000)
  assert.match(text, /^Work \| 31 min \| Leave by /)
  assert.ok(text.includes(`${leave.getHours()}:${String(leave.getMinutes()).padStart(2, "0")}`))
  assert.match(text, /Up 6 min/)
  assert.equal(widget.url, "scriptable:///run/Glance%20ETA")
  assert.ok(widget.refreshAfterDate - now < 6 * 60000)
  assert.ok(urls[0].endsWith("key=k%261"))
})

test("says leave now once the time has come, and forgets old deadlines", async () => {
  const soon = await run({ family: "small", disk: diskWith({ destination: work, arriveBy: Date.now() + 600000 }) })
  assert.match(soon.text, /Leave now/)
  const past = await run({ family: "small", disk: diskWith({ destination: work, arriveBy: Date.now() - 1 }) })
  assert.doesNotMatch(past.text, /Leave/)
})

test("every widget size renders", async () => {
  for (const family of ["accessoryInline", "accessoryCircular", "accessoryRectangular", "medium", "large"]) {
    const { text } = await run({ family, disk: diskWith({ destination: work }) })
    assert.match(text, /31 min/, family)
  }
})

test("widget keeps the last reading when offline, and falls back to the last location", async () => {
  const at = Date.now() - 1200000
  const old = await run({
    family: "small", status: 500, disk: diskWith({ destination: work, samples: [{ at, seconds: 1200 }] }),
  })
  assert.match(old.text, /20 min/)
  const noGps = await run({
    family: "small", location: null, disk: diskWith({ destination: work, origin: { lat: 8, lon: 9 } }),
  })
  assert.match(noGps.urls[0], /calculateRoute\/8,9:3,4/)
})

test("explains a bad key, a used-up limit and missing location", async () => {
  const disk = () => diskWith({ destination: work })
  assert.match((await run({ family: "small", status: 403, disk: disk() })).text, /API key/)
  assert.match((await run({ family: "small", status: 429, disk: disk() })).text, /free limit/)
  assert.match((await run({ family: "small", location: null, disk: disk() })).text, /Allow location/)
})

test("sets and clears an arrival time, rolling past times to tomorrow", async () => {
  const picked = new Date(Date.now() - 60000)
  const { prompts, state } = await run({
    disk: diskWith({ destination: work }),
    answers: ["Set arrival time", picked, "10 min", "Preview widget", "Clear arrival time", null],
  })
  const afterSetting = prompts.find(p => p.message?.includes("Leave by"))
  assert.ok(afterSetting)
  assert.equal(state.arriveBy, null)

  const kept = await run({
    disk: diskWith({ destination: work }), answers: ["Set arrival time", picked, "10 min", null],
  })
  const hoursAway = (kept.state.arriveBy - Date.now()) / 3600000
  assert.ok(hoursAway > 22 && hoursAway < 26)
  assert.equal(kept.state.bufferMinutes, 10)
})

test("switching to a saved place clears the old deadline and trend", async () => {
  const gym = { name: "Gym", address: "", lat: 5, lon: 6 }
  const { state } = await run({
    disk: diskWith({
      destination: work, places: [work, gym], arriveBy: Date.now() + 3600000, samples: [{ at: Date.now(), seconds: 60 }],
    }),
    answers: ["Change destination", "Gym", null],
  })
  assert.deepEqual(state.places.map(p => p.name), ["Gym", "Work"])
  assert.equal(state.arriveBy, null)
  assert.equal(state.samples.length, 1)
})
