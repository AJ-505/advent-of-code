package main

import "core:os"
import "core:strings"
import "core:fmt"
import "core:slice"
import "core:strconv"

main :: proc() {
  data, err := os.read_entire_file("input.txt", context.allocator)
  if err != nil {return}
  defer delete(data, context.allocator)

  numberStrings := string(data)
  entries := make(map[int]int)
  defer delete(entries)

  for line in strings.split_lines_iterator(&numberStrings) {
    if (line == " " || line == "") {return}
    number, parsed_correctly := strconv.parse_int(line, 10)

    if number in entries {
      entries[number] += 1
    } else {entries[number] = 1}

  }

  final: [3][2]int = {}

  for k, v in entries {
    for i := 0; i < 3; i+=1 {
      if final[i][1] == 0 || final[i][1] > v {
        fmt.println("k: ", k, "v: ", v)
        final[i] = {k,v}
        break
      }
    }
  }

  fmt.println(final)

  fmt.println(slice.reduce(final[:], 1, proc(acc: int, curr: [2]int) -> int {
    return acc * curr[0]
  }))
}
