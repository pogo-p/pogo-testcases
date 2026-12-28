// want: exits

package main

import (
	"context"
	"os"
	"os/signal"
	"syscall"
)

type opts struct{ done chan int }
type srv struct{ o opts }

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), os.Interrupt, syscall.SIGTERM)
	defer stop()
	o := opts{done: make(chan int)}
	s := &srv{o: o}
	go func() { <-ctx.Done(); close(s.o.done) }()
	<-o.done
}
