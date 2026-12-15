package main

import "core:fmt"
import "core:os"
import "core:strings"

SIDE_COUNT :: 4
TOP :: 0
BOTTOM :: 1
LEFT :: 2
RIGHT :: 3
INF :: i64(1) << 60
EXPANSION_LEVELS :: 9
ROOM_NAME_INDEX :: 6

Room :: struct {
	name:      u8,
	template:  [dynamic]string,
	mundane:   [dynamic]string,
}

Heap_Item :: struct {
	dist:  i64,
	state: int,
}

Min_Heap :: struct {
	items: [dynamic]Heap_Item,
}

heap_push :: proc(heap: ^Min_Heap, item: Heap_Item) {
	items := &heap.items
	append(items, item)
	i := len(items) - 1
	for i > 0 {
		parent := (i - 1) / 2
		if items[parent].dist <= items[i].dist {
			break
		}
		items[parent], items[i] = items[i], items[parent]
		i = parent
	}
}

heap_pop :: proc(heap: ^Min_Heap) -> Heap_Item {
	items := &heap.items
	top := items[0]
	last := pop(items)
	n := len(items)
	if n > 0 {
		items[0] = last
		i := 0
		for {
			left := 2*i + 1
			if left >= n {
				break
			}
			right := left + 1
			smallest := left
			if right < n && items[right].dist < items[left].dist {
				smallest = right
			}
			if items[smallest].dist >= items[i].dist {
				break
			}
			items[i], items[smallest] = items[smallest], items[i]
			i = smallest
		}
	}
	return top
}

parse_rooms :: proc(text: string) -> (rooms: [dynamic]Room, index_by_code: [128]int) {
	for i in 0 ..< 128 {
		index_by_code[i] = -1
	}
	lines, _ := strings.split_lines(text)
	defer delete(lines)

	i := 0
	for i < len(lines) {
		for i < len(lines) && len(strings.trim_space(lines[i])) == 0 {
			i += 1
		}
		if i >= len(lines) {
			break
		}
		header := strings.trim_space(lines[i])
		i += 1
		name := header[ROOM_NAME_INDEX]

		for i < len(lines) && len(strings.trim_space(lines[i])) == 0 {
			i += 1
		}
		template := make([dynamic]string)
		for i < len(lines) && len(strings.trim_space(lines[i])) != 0 {
			append(&template, strings.trim_space(lines[i]))
			i += 1
		}

		for i < len(lines) && len(strings.trim_space(lines[i])) == 0 {
			i += 1
		}
		mundane := make([dynamic]string)
		for i < len(lines) && len(strings.trim_space(lines[i])) != 0 {
			append(&mundane, strings.trim_space(lines[i]))
			i += 1
		}

		index_by_code[int(name)] = len(rooms)
		append(&rooms, Room{name = name, template = template, mundane = mundane})
	}
	return
}

room_distances :: proc(mundane: []string) -> (result: [SIDE_COUNT][SIDE_COUNT]i64) {
	n := len(mundane)
	for i in 0 ..< SIDE_COUNT {
		for j in 0 ..< SIDE_COUNT {
			result[i][j] = INF
		}
	}

	port_r := [SIDE_COUNT]int{}
	port_c := [SIDE_COUNT]int{}
	for c in 0 ..< n {
		if mundane[0][c] == u8('.') {
			port_c[TOP] = c
			break
		}
	}
	for c in 0 ..< n {
		if mundane[n - 1][c] == u8('.') {
			port_c[BOTTOM] = c
			break
		}
	}
	for r in 0 ..< n {
		if mundane[r][0] == u8('.') {
			port_r[LEFT] = r
			break
		}
	}
	for r in 0 ..< n {
		if mundane[r][n - 1] == u8('.') {
			port_r[RIGHT] = r
			break
		}
	}
	port_r[BOTTOM] = n - 1
	port_c[RIGHT] = n - 1

	for side in 0 ..< SIDE_COUNT {
		dist := make([]i32, n*n)
		defer delete(dist)
		for i in 0 ..< n*n {
			dist[i] = -1
		}
		queue := make([]int, n*n)
		defer delete(queue)
		head := 0
		tail := 0
		start := port_r[side]*n + port_c[side]
		dist[start] = 0
		queue[tail] = start
		tail += 1

		for head < tail {
			cell := queue[head]
			head += 1
			r := cell / n
			c := cell % n
			next_dist := dist[cell] + 1
			if r > 0 && mundane[r-1][c] == u8('.') && dist[cell-n] < 0 {
				dist[cell-n] = next_dist
				queue[tail] = cell - n
				tail += 1
			}
			if r+1 < n && mundane[r+1][c] == u8('.') && dist[cell+n] < 0 {
				dist[cell+n] = next_dist
				queue[tail] = cell + n
				tail += 1
			}
			if c > 0 && mundane[r][c-1] == u8('.') && dist[cell-1] < 0 {
				dist[cell-1] = next_dist
				queue[tail] = cell - 1
				tail += 1
			}
			if c+1 < n && mundane[r][c+1] == u8('.') && dist[cell+1] < 0 {
				dist[cell+1] = next_dist
				queue[tail] = cell + 1
				tail += 1
			}
		}

		for target in 0 ..< SIDE_COUNT {
			d := dist[port_r[target]*n + port_c[target]]
			if d >= 0 {
				result[side][target] = i64(d)
			}
		}
	}
	return
}

compose_block :: proc(
	template: []string,
	weights: [][SIDE_COUNT][SIDE_COUNT]i64,
	index_by_code: ^[128]int,
) -> (result: [SIDE_COUNT][SIDE_COUNT]i64) {
	n := len(template)
	state_count := n * n * SIDE_COUNT
	for i in 0 ..< SIDE_COUNT {
		for j in 0 ..< SIDE_COUNT {
			result[i][j] = INF
		}
	}

	for side in 0 ..< SIDE_COUNT {
		dist := make([]i64, state_count)
		defer delete(dist)
		for i in 0 ..< state_count {
			dist[i] = INF
		}
		heap := Min_Heap{items = make([dynamic]Heap_Item)}
		defer delete(heap.items)

		for i in 0 ..< n {
			r := 0
			c := 0
			switch side {
			case TOP:
				r = 0
				c = i
			case BOTTOM:
				r = n - 1
				c = i
			case LEFT:
				r = i
				c = 0
			case RIGHT:
				r = i
				c = n - 1
			}
			id := ((r*n + c) << 2) | side
			dist[id] = 0
			heap_push(&heap, Heap_Item{dist = 0, state = id})
		}

		for len(heap.items) > 0 {
			item := heap_pop(&heap)
			d := item.dist
			id := item.state
			if d != dist[id] {
				continue
			}

			p := id & 3
			tile := id >> 2
			c := tile % n
			r := (tile - c) / n
			code := template[r][c]
			room_index := index_by_code[int(code)]
			room_weights := weights[room_index]

			for q in 0 ..< SIDE_COUNT {
				if q == p {
					continue
				}
				w := room_weights[p][q]
				if w >= INF {
					continue
				}
				next_id := (tile << 2) | q
				next_dist := d + w
				if next_dist < dist[next_id] {
					dist[next_id] = next_dist
					heap_push(&heap, Heap_Item{dist = next_dist, state = next_id})
				}
			}

			nr := 0
			nc := 0
			np := 0
			moved := false
			switch p {
			case TOP:
				if r > 0 {
					nr = r - 1
					nc = c
					np = BOTTOM
					moved = true
				}
			case BOTTOM:
				if r+1 < n {
					nr = r + 1
					nc = c
					np = TOP
					moved = true
				}
			case LEFT:
				if c > 0 {
					nr = r
					nc = c - 1
					np = RIGHT
					moved = true
				}
			case RIGHT:
				if c+1 < n {
					nr = r
					nc = c + 1
					np = LEFT
					moved = true
				}
			}
			if moved {
				next_id := ((nr*n + nc) << 2) | np
				next_dist := d + 1
				if next_dist < dist[next_id] {
					dist[next_id] = next_dist
					heap_push(&heap, Heap_Item{dist = next_dist, state = next_id})
				}
			}
		}

		for target in 0 ..< SIDE_COUNT {
			best := INF
			for i in 0 ..< n {
				r := 0
				c := 0
				switch target {
				case TOP:
					r = 0
					c = i
				case BOTTOM:
					r = n - 1
					c = i
				case LEFT:
					r = i
					c = 0
				case RIGHT:
					r = i
					c = n - 1
				}
				id := ((r*n + c) << 2) | target
				if dist[id] < best {
					best = dist[id]
				}
			}
			result[side][target] = best
		}
	}
	return
}

main :: proc() {
	data, err := os.read_entire_file("input.txt", context.allocator)
	if err != nil {
		return
	}
	defer delete(data)

	rooms, index_by_code := parse_rooms(string(data))
	defer {
		for &room in rooms {
			delete(room.template)
			delete(room.mundane)
		}
		delete(rooms)
	}

	weights := make([][SIDE_COUNT][SIDE_COUNT]i64, len(rooms))
	defer delete(weights)
	for room, i in rooms {
		weights[i] = room_distances(room.mundane[:])
	}

	next_weights := make([][SIDE_COUNT][SIDE_COUNT]i64, len(rooms))
	defer delete(next_weights)
	for _ in 0 ..< EXPANSION_LEVELS {
		for room, i in rooms {
			next_weights[i] = compose_block(room.template[:], weights, &index_by_code)
		}
		weights, next_weights = next_weights, weights
	}

	start_index := index_by_code[int('T')]
	answer := weights[start_index][LEFT][RIGHT]
	fmt.println(answer)
}
