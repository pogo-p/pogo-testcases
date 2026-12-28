// want: exits

package main

import (
	"container/heap"
	"os"
	"os/signal"
	"sort"
	"syscall"
)

func main() {
	sig := make(chan os.Signal, 1)
	signal.Notify(sig, syscall.SIGTERM)
	h := &ints{sort.IntSlice{5, 2, 8}}
	heap.Init(h)
	heap.Push(h, 1)
	<-sig
	for _, want := range []int{1, 2, 5, 8} {
		if heap.Pop(h) != want {
			select {}
		}
	}
}

type ints struct{ sort.IntSlice }

func (h *ints) Push(x any) { h.IntSlice = append(h.IntSlice, x.(int)) }
func (h *ints) Pop() any {
	n := len(h.IntSlice) - 1
	x := h.IntSlice[n]
	h.IntSlice = h.IntSlice[:n]
	return x
}
