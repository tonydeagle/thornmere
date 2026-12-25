// All times are instants. Local noon avoids the missing or repeated hour at DST.
function schedule(now, lat, lon, compute) {
    const events = []
    let today
    for (let n = -1; n <= 1; ++n) {
        const noon = new Date(now.getFullYear(), now.getMonth(), now.getDate()+n, 12)
        const sun = compute(lat, lon, noon.getTime(), -noon.getTimezoneOffset())
        if (!n) today = sun
        if (sun.kind === "normal") {
            events.push({at: Math.round(sun.riseMs / 60000) * 60000, day: true})
            events.push({at: Math.round(sun.setMs / 60000) * 60000, day: false})
        }
    }
    events.sort((a,b) => a.at - b.at)
    let current = {at:0, day: today.kind === "midnightSun"}
    let next = null
    for (const e of events) {
        if (e.at <= now.getTime()) current = e
        else {next = e; break}
    }
    if (today.kind === "normal") {today.riseMs = Math.round(today.riseMs/60000)*60000; today.setMs = Math.round(today.setMs/60000)*60000}
    else current = {at:new Date(now.getFullYear(),now.getMonth(),now.getDate()).getTime(),
                    day:today.kind === "midnightSun"}
    return { today: today, day: current.day, at: current.at, next: next }
}
// Without a location, whichever edition is showing is the right one.
function unplaced(night) {
    return { today: {kind: "unknown", riseMs: null, setMs: null}, day: !night, at: 0, next: null }
}
function clean(value) {
    return String(value).slice(0,60).replace(/[<>&]/g, "").replace(/[\u0000-\u001f\u007f-\u009f\u200e\u200f\u202a-\u202e\u2066-\u2069]/g, " ")
}
// The settings control.py checked and printed, or null if there are none.
function options(text) {
    try {
        const data = JSON.parse(text)
        if (typeof data.theme !== "string" || typeof data.saver !== "boolean") return null
        return {theme:data.theme, saver:data.saver, live:typeof data.liveSky === "string" ? data.liveSky : "",
                mode:data.mode || (data.auto === false && !data.applied ? "keep" : "year"), applied:data.applied || "",
                weather:data.weather !== false, auto:data.auto !== false, event:Number(data.event || 0)}
    } catch (_) { return null }
}
// A place from control.py, or null.
function found(text) {
    try {
        const data = JSON.parse(text)
        if (typeof data.latitude !== "number" || Math.abs(data.latitude) > 90) return null
        if (typeof data.longitude !== "number" || Math.abs(data.longitude) > 180) return null
        return {latitude:data.latitude, longitude:data.longitude, place:clean(data.place || "")}
    } catch (_) { return null }
}
if (typeof module !== "undefined") module.exports = {schedule, unplaced, clean, options, found}
