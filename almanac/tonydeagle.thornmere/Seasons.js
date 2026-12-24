// Order matches the four buttons and the wallpaper installer.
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
    if (index < 0) return night ? "1-the-wakeful-tree.png" : "1-the-long-road.png"
    return plates[index] + (night ? "-night" : "") + ".png"
}
function seasonal(season) {
    return {spring:"rain",summer:"clear",autumn:"mist",winter:"snow",classic:"none"}[mode(season)] || "none"
}
function weather(text) {
    let code
    try { code = JSON.parse(text).current.weather_code } catch (_) { return "none" }
    if (!Number.isInteger(code) || code < 0) return "none"
    if ([71,73,75,77,85,86].includes(code)) return "snow"
    if ([45,48].includes(code)) return "mist"
    if ([51,53,55,56,57,61,63,65,66,67,80,81,82,95,96,99].includes(code)) return "rain"
    if (code <= 3) return code >= 2 ? "cloud" : "clear"
    return "none"
}
function coordinates(lat, lon) {
    if (!Number.isFinite(lat) || !Number.isFinite(lon) || Math.abs(lat)>90 || Math.abs(lon)>180) return ""
    return lat.toFixed(1) + "," + lon.toFixed(1)
}
if (typeof module !== "undefined") module.exports = {calendar, mode, file, seasonal, weather, coordinates}
