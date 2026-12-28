// want: exits

package main

import (
	"context"
	"os/signal"
	"syscall"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()
	_ = ctx
	h := &hub{subs: map[chan int]bool{}, reg: make(chan chan int), unreg: make(chan chan int), done: make(chan struct{})}
	go h.run(ctx)
	c := make(chan int, 1)
	select {
	case h.reg <- c:
	case <-h.done:
		return
	}
	<-ctx.Done()
	select {
	case h.unreg <- c:
	case <-h.done:
	}
	<-h.done
}

type hub struct {
	subs       map[chan int]bool
	reg, unreg chan chan int
	done       chan struct{}
}

func (h *hub) run(ctx context.Context) {
	defer close(h.done)
	for {
		select {
		case c := <-h.reg:
			h.subs[c] = true
		case c := <-h.unreg:
			delete(h.subs, c)
		case <-ctx.Done():
			return
		}
	}
}
func init() {
}
