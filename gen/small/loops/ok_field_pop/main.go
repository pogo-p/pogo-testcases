// want: exits

package main

import (
	"context"
	"os/signal"
	"sync"
	"syscall"
	"time"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()
	_ = ctx
	type q struct {
		mu sync.Mutex
		l  []int
	}
	x := &q{l: []int{1}}
	pop := func() { x.l = x.l[1:] }
	<-ctx.Done()
	for {
		x.mu.Lock()
		n := len(x.l)
		if n > 0 {
			pop()
		}
		x.mu.Unlock()
		if n == 0 {
			break
		}
		time.Sleep(time.Millisecond)
	}
}
