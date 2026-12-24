import * as s from "../../../packages/core/test/scenarios.ts";
const day = s.chatToday();
console.log(JSON.stringify({
  packing: Object.fromEntries(Object.entries(s.packingScenarios).map(([key,[trip,activities,weather]]) =>
    [key,{trip,activities,weather}])),
  outfits: s.outfitScenarios,
  readiness: s.readinessScenarios,
  chatImport: s.chatScenarios,
  readinessToday: s.READINESS_NOW.slice(0,10),
  chatToday: [day.getFullYear(),day.getMonth()+1,day.getDate()].map(n=>String(n).padStart(2,"0")).join("-")
},null,2));
