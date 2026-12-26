// GlanceETA for Scriptable (https://scriptable.app)
// Shows the live drive time to your destination on the Home or Lock Screen.
// Run it once in the app to set it up, then add a Scriptable widget that uses it.
// Setup steps: https://github.com/VinceInts/glance-eta

const KEY_NAME = "glance-eta.tomtom-key"
const TREND_WINDOW_MS = 30 * 60 * 1000

const files = FileManager.local()
const statePath = files.joinPath(files.documentsDirectory(), "glance-eta.json")

// ---------- Saved state ----------

function loadState() {
  const empty = { places: [], destination: null, arriveBy: null, bufferMinutes: 0, samples: [], origin: null }
  try {
    return { ...empty, ...JSON.parse(files.readString(statePath)) }
  } catch {
    return empty // First run, or an unreadable file.
  }
}

function saveState(state) {
  files.writeString(statePath, JSON.stringify(state))
}

function setDestination(state, place) {
  const same = p => p.lat === place.lat && p.lon === place.lon
  state.places = [place, ...state.places.filter(p => !same(p))].slice(0, 8)
  state.destination = place
  state.arriveBy = null
  state.bufferMinutes = 0
  state.samples = []
}

// ---------- TomTom ----------

async function getJSON(url) {
  const request = new Request(url)
  request.timeoutInterval = 15
  const text = await request.loadString()
  const status = request.response.statusCode
  if (status === 401 || status === 403) throw new Error("TomTom didn't accept your API key.")
  if (status === 429) throw new Error("TomTom's free limit has been reached for now.")
  if (status !== 200) throw new Error(`TomTom returned an error (${status}).`)
  return JSON.parse(text)
}

async function fetchDriveSeconds(from, to) {
  const route = `${from.lat},${from.lon}:${to.lat},${to.lon}`
  const key = encodeURIComponent(Keychain.get(KEY_NAME))
  const data = await getJSON(
    `https://api.tomtom.com/routing/1/calculateRoute/${route}/json?traffic=true&travelMode=car&key=${key}`
  )
  const seconds = data.routes?.[0]?.summary?.travelTimeInSeconds
  if (!Number.isFinite(seconds)) throw new Error("No driving route found.")
  return seconds
}

async function searchPlaces(query, near) {
  const key = encodeURIComponent(Keychain.get(KEY_NAME))
  const bias = near ? `&lat=${near.lat}&lon=${near.lon}` : ""
  const data = await getJSON(
    `https://api.tomtom.com/search/2/search/${encodeURIComponent(query)}.json?limit=6${bias}&key=${key}`
  )
  return (data.results ?? []).map(result => {
    const address = result.address?.freeformAddress ?? ""
    return {
      name: result.poi?.name ?? address,
      address,
      lat: result.position.lat,
      lon: result.position.lon,
    }
  })
}

// ---------- Trip ----------

async function currentOrigin(state) {
  try {
    Location.setAccuracyToHundredMeters()
    const here = await Location.current()
    state.origin = { lat: here.latitude, lon: here.longitude }
  } catch {
    // Widgets sometimes can't get a location. The last known one is close enough.
  }
  if (!state.origin) throw new Error("Allow location for Scriptable in Settings.")
  return state.origin
}

/** Adds a fresh reading to the state. Returns an error message, or null. */
async function refresh(state) {
  try {
    const origin = await currentOrigin(state)
    const seconds = await fetchDriveSeconds(origin, state.destination)
    const now = Date.now()
    state.samples = [...state.samples.filter(s => now - s.at <= TREND_WINDOW_MS), { at: now, seconds }]
    saveState(state)
    return null
  } catch (error) {
    return error.message
  }
}

/** Everything the widget and the menu show, worked out from the state. */
function summarize(state) {
  const latest = state.samples[state.samples.length - 1]
  if (!latest) return null
  const deadline = state.arriveBy > Date.now() ? state.arriveBy : null
  const leaveBy = deadline && deadline - latest.seconds * 1000 - state.bufferMinutes * 60000
  const change = Math.round((latest.seconds - state.samples[0].seconds) / 60)
  return {
    drive: durationText(latest.seconds),
    arrival: new Date(latest.at + latest.seconds * 1000),
    updated: new Date(latest.at),
    leaveBy: leaveBy && new Date(leaveBy),
    leaveNow: Boolean(leaveBy) && leaveBy <= Date.now(),
    trend: change === 0 ? "Steady" : change > 0 ? `Up ${change} min` : `Down ${-change} min`,
  }
}

function durationText(seconds) {
  const minutes = Math.ceil(seconds / 60)
  if (minutes < 60) return `${minutes} min`
  const rest = minutes % 60
  return rest ? `${Math.floor(minutes / 60)} hr ${rest} min` : `${minutes / 60} hr`
}

function timeText(date) {
  const formatter = new DateFormatter()
  formatter.useNoDateStyle()
  formatter.useShortTimeStyle()
  return formatter.string(date)
}

/** The next time the clock shows this hour and minute, so 7:00 picked at 11 PM is tomorrow. */
function nextOccurrence(picked) {
  const next = new Date()
  next.setHours(picked.getHours(), picked.getMinutes(), 0, 0)
  if (next.getTime() <= Date.now()) next.setDate(next.getDate() + 1)
  return next.getTime()
}

// ---------- Widget ----------

function buildWidget(state, error, family) {
  const widget = new ListWidget()
  widget.url = `scriptable:///run/${encodeURIComponent(Script.name())}`

  const info = state.destination && summarize(state)
  // iOS treats this as the earliest time, not a promise.
  const minutes = info?.leaveBy ? 5 : 15
  widget.refreshAfterDate = new Date(Date.now() + minutes * 60000)

  if (!info) {
    addLine(widget, error ?? "Tap to set up GlanceETA", Font.caption1()).lineLimit = 0
    return widget
  }

  const leaveText = info.leaveNow ? "Leave now" : info.leaveBy && `Leave by ${timeText(info.leaveBy)}`

  if (family === "accessoryInline") {
    addLine(widget, leaveText ? `${info.drive} · ${leaveText}` : `${info.drive} drive`, Font.body())
    return widget
  }
  if (family === "accessoryCircular") {
    addLine(widget, info.drive, Font.boldSystemFont(14)).centerAlignText()
    return widget
  }
  if (family === "accessoryRectangular") {
    addLine(widget, state.destination.name, Font.headline())
    addLine(widget, info.drive, Font.boldSystemFont(16))
    addLine(widget, leaveText ?? `As of ${timeText(info.updated)}`, Font.caption1())
    return widget
  }

  addLine(widget, state.destination.name, Font.headline())
  widget.addSpacer()
  addLine(widget, info.drive, Font.boldRoundedSystemFont(32))
  addLine(widget, leaveText ?? `Arrive ${timeText(info.arrival)}`, Font.semiboldSystemFont(14))
  widget.addSpacer()
  addLine(widget, `${info.trend} · ${timeText(info.updated)}`, Font.caption1()).textOpacity = 0.6
  return widget
}

function addLine(widget, text, font) {
  const line = widget.addText(text)
  line.font = font
  line.minimumScaleFactor = 0.6
  line.lineLimit = 1
  return line
}

// ---------- Menus (when run in the app) ----------

/** Shows a list of choices. Returns the chosen one's value, or null if cancelled. */
async function choose(title, message, options, cancel = "Cancel") {
  const alert = new Alert()
  alert.title = title
  alert.message = message
  for (const option of options) alert.addAction(option.label)
  alert.addCancelAction(cancel)
  const index = await alert.presentSheet()
  return index === -1 ? null : options[index].value
}

async function ask(title, message, placeholder, secure = false) {
  const alert = new Alert()
  alert.title = title
  alert.message = message
  if (secure) alert.addSecureTextField(placeholder)
  else alert.addTextField(placeholder)
  alert.addAction("Continue")
  alert.addCancelAction("Cancel")
  if ((await alert.presentAlert()) === -1) return null
  return alert.textFieldValue(0).trim() || null
}

async function notify(title, message) {
  const alert = new Alert()
  alert.title = title
  alert.message = message
  alert.addAction("OK")
  await alert.presentAlert()
}

async function askForKey() {
  const key = await ask(
    "TomTom API key",
    "Paste your free key from developer.tomtom.com. It's stored in this phone's Keychain.",
    "API key",
    true
  )
  if (key) Keychain.set(KEY_NAME, key)
  return Boolean(key)
}

async function pickDestination(state) {
  let place = null
  if (state.places.length > 0) {
    place = await choose("Where to?", "", [
      ...state.places.map(p => ({ label: p.name, value: p })),
      { label: "Search for a place…", value: "search" },
    ])
    if (!place) return false
  }
  if (!place || place === "search") {
    const query = await ask("Search", "Enter a place or address.", "Place or address")
    if (!query) return false
    try {
      await currentOrigin(state)
    } catch {
      // Search still works, just without favoring nearby places.
    }
    let results
    try {
      results = await searchPlaces(query, state.origin)
    } catch (error) {
      await notify("Search didn't work", error.message)
      return false
    }
    if (results.length === 0) {
      await notify("Nothing found", `No results for "${query}".`)
      return false
    }
    place = await choose("Pick a place", "", results.map(r => ({
      label: r.name === r.address ? r.name : `${r.name}, ${r.address}`,
      value: r,
    })))
    if (!place) return false
  }
  setDestination(state, place)
  saveState(state)
  return true
}

async function pickArrival(state) {
  const picker = new DatePicker()
  picker.initialDate = new Date(state.arriveBy ?? Date.now() + 3600000)
  let picked
  try {
    picked = await picker.pickTime()
  } catch {
    return // Cancelled.
  }
  if (!picked) return
  const buffer = await choose(
    "Extra time?",
    "For parking and walking in.",
    [0, 5, 10, 15, 30].map(n => ({ label: n ? `${n} min` : "None", value: n }))
  )
  if (buffer === null) return
  state.arriveBy = nextOccurrence(picked)
  state.bufferMinutes = buffer
  saveState(state)
}

async function runMenu(state) {
  if (!Keychain.contains(KEY_NAME) && !(await askForKey())) return
  if (!state.destination && !(await pickDestination(state))) return

  let error = await refresh(state)
  while (true) {
    const info = summarize(state)
    const lines = []
    if (info) {
      lines.push(`Leave now, arrive ${timeText(info.arrival)}`)
      if (info.leaveBy) lines.push(info.leaveNow ? "Leave now to be on time" : `Leave by ${timeText(info.leaveBy)}`)
      lines.push(`${info.trend} · Updated ${timeText(info.updated)}`)
    }
    if (error) lines.push(error)

    const hasDeadline = Boolean(info?.leaveBy)
    const action = await choose(
      info ? `${state.destination.name}: ${info.drive}` : state.destination.name,
      lines.join("\n"),
      [
        { label: "Refresh", value: "refresh" },
        { label: "Change destination", value: "destination" },
        { label: hasDeadline ? "Change arrival time" : "Set arrival time", value: "arrival" },
        ...(hasDeadline ? [{ label: "Clear arrival time", value: "clear" }] : []),
        { label: "Preview widget", value: "preview" },
        { label: "Change API key", value: "key" },
      ],
      "Done"
    )

    if (action === null) return
    if (action === "refresh") error = await refresh(state)
    if (action === "destination" && (await pickDestination(state))) error = await refresh(state)
    if (action === "arrival") await pickArrival(state)
    if (action === "clear") {
      state.arriveBy = null
      state.bufferMinutes = 0
      saveState(state)
    }
    if (action === "preview") await buildWidget(state, error, "small").presentSmall()
    if (action === "key" && (await askForKey())) error = await refresh(state)
  }
}

// ---------- Start ----------

const state = loadState()
if (config.runsInWidget) {
  const ready = state.destination && Keychain.contains(KEY_NAME)
  const error = ready ? await refresh(state) : null
  Script.setWidget(buildWidget(state, error, config.widgetFamily))
} else {
  await runMenu(state)
  // Hands iOS an up-to-date widget; it decides when to redraw it.
  Script.setWidget(buildWidget(state, null, "small"))
}
Script.complete()
