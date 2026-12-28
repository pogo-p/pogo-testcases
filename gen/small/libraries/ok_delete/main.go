// want: exits

package main

import (
	"maps"
	"os"
	"os/signal"
	"slices"
	"syscall"
)

func main() {
	sig := make(chan os.Signal, 1)
	signal.Notify(sig, syscall.SIGTERM)
	xs := []int{3, 1, 2, 3}
	slices.Sort(xs)
	xs = slices.Compact(xs)
	xs = slices.Delete(xs, 0, 1)
	m := map[int]bool{}
	maps.Copy(m, map[int]bool{2: true, 3: false})
	maps.DeleteFunc(m, func(_ int, v bool) bool { return !v })
	<-sig
	if !slices.Equal(xs, []int{2, 3}) || !m[2] || len(m) != 1 || slices.Index(xs, 3) != 1 {
		select {}
	}
}
