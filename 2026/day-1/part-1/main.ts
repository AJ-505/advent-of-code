import fs from "fs";

const numberStrings = fs.readFileSync("input.txt")
  .toString()
  .split("\n").filter(x => x !== " " && x !== "").map(x => +x)

const entries: Record<string, number> = {};

for (const n of numberStrings) {
  if (!entries[n]) { entries[n] = 1 }
  else entries[n] += 1
}

const answer = Object.entries(entries)
  .sort((a, b) => { return b[1] - a[1] })
  .slice(0, 3)
  .reduce((a, b) => a * Number(b[0]), 1);

console.log(answer)
