// want: exits

package main

import (
	"context"
	"os/signal"
	"syscall"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGTERM)
	defer stop()
	s := srv{quit: make(chan int), done: make(chan int)}
	go s.run()
	<-ctx.Done()
	close(s.quit)
	<-s.done
}

type srv struct{ quit, done chan int }

func (s *srv) run() { <-s.quit; close(s.done) }
