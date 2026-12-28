// want: hangs

package main

import (
	"context"
	"os/signal"
	"syscall"
)

type worker struct {
	quit chan struct{}
	done chan struct{}
	next *worker
}

func newWorker() *worker {
	w := &worker{quit: make(chan struct{}), done: make(chan struct{})}
	go func() {
		defer close(w.done)
		<-w.quit
		<-w.next.done
	}()
	return w
}

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGTERM)
	defer stop()
	var ws []*worker
	for range 2 {
		ws = append(ws, newWorker())
	}
	for i := range ws {
		ws[i].next = ws[(i+1)%len(ws)]
	}
	<-ctx.Done()
	for _, w := range ws {
		close(w.quit)

	}
	for _, w := range ws {
		<-w.done
	}
}
