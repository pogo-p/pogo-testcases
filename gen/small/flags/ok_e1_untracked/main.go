// want: exits

package main

import (
	"context"
	"os/signal"
	"sync/atomic"
	"syscall"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()
	_ = ctx
	c := make(chan int)
	wait := &grp{done: c}
	wait.add(2)
	for range 2 {
		go func() { <-ctx.Done(); wait.end() }()
	}
	<-c
}

type grp struct {
	n    atomic.Int32
	done chan int
}

func (g *grp) add(k int) { g.n.Add(int32(k)) }
func (g *grp) end() {
	if g.n.Add(-1) == 0 {
		close(g.done)
	}
}
func init() {
}
