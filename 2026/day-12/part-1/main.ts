import fs from "node:fs";

const SIDE_COUNT = 4;
const TOP = 0;
const BOTTOM = 1;
const LEFT = 2;
const RIGHT = 3;
const INF = Number.MAX_SAFE_INTEGER;
const EXPANSION_LEVELS = 9;

type Matrix = number[][];
type Room = {
  name: string;
  template: string[];
  mundane: string[];
};

function parseRooms(text: string): Room[] {
  const lines = text.split(/\r?\n/);
  const rooms: Room[] = [];
  let cursor = 0;

  const readGrid = (): string[] => {
    while (cursor < lines.length && lines[cursor].trim() === "") cursor++;
    const rows: string[] = [];
    while (cursor < lines.length && lines[cursor].trim() !== "") {
      rows.push(lines[cursor].trim());
      cursor++;
    }
    return rows;
  };

  while (true) {
    while (cursor < lines.length && lines[cursor].trim() === "") cursor++;
    if (cursor >= lines.length) break;
    const header = lines[cursor].trim();
    cursor++;
    const name = header.slice(6, header.length - 2);
    const template = readGrid();
    const mundane = readGrid();
    rooms.push({ name, template, mundane });
  }

  return rooms;
}

function roomDistances(mundane: string[]): Matrix {
  const n = mundane.length;
  const portRows = [0, n - 1, 0, 0];
  const portCols = [0, 0, 0, n - 1];
  portCols[TOP] = mundane[0].indexOf(".");
  portCols[BOTTOM] = mundane[n - 1].indexOf(".");
  portRows[LEFT] = mundane.findIndex((row) => row[0] === ".");
  portRows[RIGHT] = mundane.findIndex((row) => row[n - 1] === ".");

  const result: Matrix = Array.from({ length: SIDE_COUNT }, () =>
    new Array<number>(SIDE_COUNT).fill(INF),
  );

  for (let side = 0; side < SIDE_COUNT; side++) {
    const dist = new Int32Array(n * n).fill(-1);
    const queue = new Int32Array(n * n);
    let head = 0;
    let tail = 0;
    const start = portRows[side] * n + portCols[side];
    dist[start] = 0;
    queue[tail++] = start;

    while (head < tail) {
      const cell = queue[head++];
      const r = Math.floor(cell / n);
      const c = cell % n;
      const nextDist = dist[cell] + 1;

      if (r > 0 && mundane[r - 1][c] === "." && dist[cell - n] < 0) {
        dist[cell - n] = nextDist;
        queue[tail++] = cell - n;
      }
      if (r + 1 < n && mundane[r + 1][c] === "." && dist[cell + n] < 0) {
        dist[cell + n] = nextDist;
        queue[tail++] = cell + n;
      }
      if (c > 0 && mundane[r][c - 1] === "." && dist[cell - 1] < 0) {
        dist[cell - 1] = nextDist;
        queue[tail++] = cell - 1;
      }
      if (c + 1 < n && mundane[r][c + 1] === "." && dist[cell + 1] < 0) {
        dist[cell + 1] = nextDist;
        queue[tail++] = cell + 1;
      }
    }

    for (let target = 0; target < SIDE_COUNT; target++) {
      const d = dist[portRows[target] * n + portCols[target]];
      if (d >= 0) result[side][target] = d;
    }
  }

  return result;
}

class MinHeap {
  private keys: number[] = [];
  private values: number[] = [];

  get size(): number {
    return this.keys.length;
  }

  push(key: number, value: number): void {
    const keys = this.keys;
    const values = this.values;
    let i = keys.length;
    keys.push(key);
    values.push(value);

    while (i > 0) {
      const parent = (i - 1) >> 1;
      if (keys[parent] <= key) break;
      keys[i] = keys[parent];
      values[i] = values[parent];
      i = parent;
    }

    keys[i] = key;
    values[i] = value;
  }

  pop(): [number, number] {
    const keys = this.keys;
    const values = this.values;
    const key = keys[0];
    const value = values[0];
    const lastKey = keys.pop()!;
    const lastValue = values.pop()!;

    if (keys.length > 0) {
      const n = keys.length;
      let i = 0;
      while (true) {
        let child = 2 * i + 1;
        if (child >= n) break;
        if (child + 1 < n && keys[child + 1] < keys[child]) child++;
        if (keys[child] >= lastKey) break;
        keys[i] = keys[child];
        values[i] = values[child];
        i = child;
      }
      keys[i] = lastKey;
      values[i] = lastValue;
    }

    return [key, value];
  }
}

function boundaryTile(side: number, index: number, n: number): [number, number] {
  if (side === TOP) return [0, index];
  if (side === BOTTOM) return [n - 1, index];
  if (side === LEFT) return [index, 0];
  return [index, n - 1];
}

function composeBlock(
  template: string[],
  weights: Matrix[],
  indexByCode: Int16Array,
): Matrix {
  const n = template.length;
  const stateCount = n * n * SIDE_COUNT;
  const result: Matrix = Array.from({ length: SIDE_COUNT }, () =>
    new Array<number>(SIDE_COUNT).fill(INF),
  );

  for (let side = 0; side < SIDE_COUNT; side++) {
    const dist = new Float64Array(stateCount).fill(INF);
    const heap = new MinHeap();

    for (let i = 0; i < n; i++) {
      const [r, c] = boundaryTile(side, i, n);
      const id = ((r * n + c) << 2) + side;
      dist[id] = 0;
      heap.push(0, id);
    }

    while (heap.size > 0) {
      const [d, id] = heap.pop();
      if (d !== dist[id]) continue;

      const p = id & 3;
      const tile = id >> 2;
      const c = tile % n;
      const r = (tile - c) / n;
      const roomIndex = indexByCode[template[r].charCodeAt(c)];
      const roomWeights = weights[roomIndex];

      for (let q = 0; q < SIDE_COUNT; q++) {
        if (q === p) continue;
        const w = roomWeights[p][q];
        if (w === INF) continue;
        const nextId = (tile << 2) + q;
        const nextDist = d + w;
        if (nextDist < dist[nextId]) {
          dist[nextId] = nextDist;
          heap.push(nextDist, nextId);
        }
      }

      let nr = -1;
      let nc = 0;
      let np = 0;
      if (p === TOP && r > 0) {
        nr = r - 1;
        nc = c;
        np = BOTTOM;
      } else if (p === BOTTOM && r + 1 < n) {
        nr = r + 1;
        nc = c;
        np = TOP;
      } else if (p === LEFT && c > 0) {
        nr = r;
        nc = c - 1;
        np = RIGHT;
      } else if (p === RIGHT && c + 1 < n) {
        nr = r;
        nc = c + 1;
        np = LEFT;
      }

      if (nr >= 0) {
        const nextId = ((nr * n + nc) << 2) + np;
        const nextDist = d + 1;
        if (nextDist < dist[nextId]) {
          dist[nextId] = nextDist;
          heap.push(nextDist, nextId);
        }
      }
    }

    for (let target = 0; target < SIDE_COUNT; target++) {
      let best = INF;
      for (let i = 0; i < n; i++) {
        const [r, c] = boundaryTile(target, i, n);
        const value = dist[((r * n + c) << 2) + target];
        if (value < best) best = value;
      }
      result[side][target] = best;
    }
  }

  return result;
}

const rooms = parseRooms(fs.readFileSync("input.txt", "utf8"));
const indexByCode = new Int16Array(128).fill(-1);
rooms.forEach((room, index) => {
  indexByCode[room.name.charCodeAt(0)] = index;
});

let weights = rooms.map((room) => roomDistances(room.mundane));
for (let level = 0; level < EXPANSION_LEVELS; level++) {
  weights = rooms.map((room) =>
    composeBlock(room.template, weights, indexByCode),
  );
}

const startIndex = indexByCode["T".charCodeAt(0)];
console.log(weights[startIndex][LEFT][RIGHT]);
