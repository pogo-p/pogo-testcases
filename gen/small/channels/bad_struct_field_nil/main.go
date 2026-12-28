// want: hangs

package main

import (
	"context"
	"os/signal"
	"syscall"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGTERM)
	defer stop()
	s := srv{done: make(chan int)}
	go s.run()
	<-ctx.Done()
	close(s.done)
	<-s.quit
}

type srv struct{ quit, done chan int }

func (s *srv) run() { <-s.done }
