// Order matches the four buttons.
const names = ["spring", "summer", "autumn", "winter"]
const plates = ["5-the-millrace", "6-the-longest-day", "7-the-hart", "8-the-homeward-light"]
function calendar(date, latitude) {
    return names[(Math.floor(((date.getMonth()+10)%12)/3)+(latitude < 0 ? 2 : 0))%4]
}
function mode(raw) {
    return names.includes(raw) || raw === "classic" || raw === "keep" ? raw : "year"
}
function file(season, night) {
    const index = names.indexOf(season)
    if (index < 0) return night ? "1-the-wakeful-tree.jpg" : "1-the-long-road.jpg"
    return plates[index] + (night ? "-night" : "") + ".jpg"
}
function seasonal(season) {
    return {spring:"rain",summer:"clear",autumn:"mist",winter:"snow",classic:"none"}[mode(season)] || "none"
}
function weather(text) {
    const kind = String(text).trim()
    return ["snow", "rain", "mist", "cloud", "clear"].includes(kind) ? kind : "none"
}
function coordinates(lat, lon) {
    if (!Number.isFinite(lat) || !Number.isFinite(lon) || Math.abs(lat)>90 || Math.abs(lon)>180) return ""
    // "-0.0" and "0.0" are the same place.
    return lat.toFixed(1).replace(/^-0\.0$/, "0.0") + "," + lon.toFixed(1).replace(/^-0\.0$/, "0.0")
}
if (typeof module !== "undefined") module.exports = {calendar, mode, file, seasonal, weather, coordinates}
