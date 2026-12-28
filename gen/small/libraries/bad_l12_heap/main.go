// want: hangs

package main

import (
	"container/heap"
	"context"
	"os/signal"
	"syscall"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()
	_ = ctx
	h := &hp{1, 2}
	<-ctx.Done()
	heap.Init(h)
}

type hp []int

func (h hp) Len() int           { return len(h) }
func (h hp) Less(i, j int) bool { select {} }
func (h hp) Swap(i, j int)      {}
func (h *hp) Push(x any)        {}
func (h *hp) Pop() any          { return nil }
