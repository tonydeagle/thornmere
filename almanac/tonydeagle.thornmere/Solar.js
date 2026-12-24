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
    return String(value).slice(0,120).replace(/</g, "‹").replace(/>/g, "›").replace(/[\r\n]/g, " ")
}
function options(text) {
    try {
        const data = JSON.parse(text)
        return {live:typeof data.live === "string" ? data.live : "", mode:data.mode || (data.auto === false && !data.applied ? "keep" : "year"), applied:data.applied, weather:data.weather !== false, auto: data.auto !== false, saver: data.saver !== false, event: Number(data.event || 0)}
    } catch (_) { return {auto:true, saver:true, weather:true, event:0} }
}
if (typeof module !== "undefined") module.exports = {schedule, unplaced, clean, options}
