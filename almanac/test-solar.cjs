const fs = require("node:fs"), assert = require("node:assert/strict"), vm = require("node:vm")
process.env.TZ = "Europe/London"
const model = require("./tonydeagle.thornmere/Solar.js")
const dir = "/usr/share/omarchy/shell/plugins/panels/elsewhen/"
function load(name, deps) {
  const scope = vm.createContext(deps)
  const raw = fs.readFileSync(dir+name+".js","utf8").replace(/^\.(pragma|import).*$/mg,"")
  vm.runInContext(raw,scope)
  return scope
}
const sun = load("Sun",{Solar:load("GlobeModel",{})})
function at(date) {return model.schedule(new Date(date),51.508,-0.125,sun.sunTimes)}
for (const day of ["2026-12-24","2027-03-28","2027-06-21","2027-10-31"]) {
  const morn = at(day+"T01:00:00"), noon = at(day+"T12:00:00"), end = at(day+"T23:59:00")
  assert.equal(morn.day,false); assert.equal(noon.day,true); assert.equal(end.day,false)
  assert.equal(morn.at,at(new Date(day+"T00:00:00").getTime()-1).at)
  assert.equal(morn.next.at,noon.at); assert.equal(noon.next.at,end.at)
  for (const transition of [morn.next,noon.next]) {
    assert.equal(at(transition.at-1).day,!transition.day)
    assert.equal(at(transition.at).day,transition.day)
  }
  assert.equal(at(end.next.at).day,true)
  console.log(day, new Date(noon.at).toTimeString(),new Date(end.at).toTimeString())
}
assert(!model.clean('<img src="https://example.invalid/">').includes("<"))
assert.equal(model.options('{"auto":false}').auto,false)
assert.equal(model.options('not json').saver,true)
const seasons = require("./tonydeagle.thornmere/Seasons.js")
const year = ["winter","winter","spring","spring","spring","summer","summer","summer","autumn","autumn","autumn","winter"]
year.forEach((season,month) => {
  const date = new Date(2028,month,1)
  assert.equal(seasons.calendar(date,54),season)
  assert.equal(seasons.calendar(date,-12),year[(month+6)%12])
  for(const night of [false,true]) {
    const img = seasons.file(season,night)
    assert(fs.existsSync(__dirname+"/../seasons/backgrounds/"+img))
    assert.equal(img.endsWith("-night.png"),night)
  }
})
assert.equal(seasons.mode("../../x"),"year")
for (const [code,kind] of [[0,"clear"],[3,"cloud"],[45,"mist"],[61,"rain"],[85,"snow"],[null,"none"],["<img>","none"]]) {
  assert.equal(seasons.weather(JSON.stringify({current:{weather_code:code}})),kind)
}
assert.equal(seasons.weather("bad input"),"none")
assert.equal(seasons.coordinates(51.508,-0.125),"51.5,-0.1")
assert.equal(seasons.coordinates(-200,0),"")
assert.equal(seasons.coordinates(NaN,NaN),"")
assert.equal(seasons.calendar(new Date(2028,0,1),NaN),"winter")
for (const night of [false,true]) {
  const nowhere = model.unplaced(night)
  assert.equal(nowhere.day,!night); assert.equal(nowhere.next,null)
  assert.equal(sun.litSpans(nowhere.today).length,0)
}
assert.equal(seasons.seasonal("winter"),"snow")
assert(!model.options('{"live":true}').live)
console.log("Both hemispheres, eight images and weather inputs passed")
process.env.TZ="Europe/Oslo"
for (const [date,expected] of [["2027-05-18",true],["2027-12-21",false]]) {
  const polar = model.schedule(new Date(date+"T12:00:00"),69.65,18.95,sun.sunTimes)
  assert.equal(polar.day,expected)
  assert.equal(polar.at,new Date(date+"T00:00:00").getTime())
}
assert.equal(model.options('{"auto":false}').mode,"keep")
console.log("Polar boundaries and manual upgrades passed")
