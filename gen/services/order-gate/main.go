// want: hangs

// order-gate holds orders back while trading is paused.
//
// Bug: shutdown never wakes the sender waiting at the paused gate.
package main

import (
	"context"
	"log"
	"os/signal"
	"sync"
	"syscall"
)

type gate struct {
	mu     sync.Mutex
	open   *sync.Cond
	paused bool
}

func newGate() *gate {
	g := &gate{paused: true}
	g.open = sync.NewCond(&g.mu)
	return g
}

// pass waits until trading isn't paused.
func (g *gate) pass() {
	g.mu.Lock()
	defer g.mu.Unlock()
	for g.paused {
		g.open.Wait()
	}
}

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGTERM, syscall.SIGINT)
	defer stop()
	g := newGate()
	var wg sync.WaitGroup
	wg.Go(func() {
		for ctx.Err() == nil {
			g.pass()
			log.Print("order sent")
		}
	})
	<-ctx.Done()
	wg.Wait()
	log.Print("stopped")
}
