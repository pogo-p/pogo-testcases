// want: exits

package main

import (
	"context"
	"log"
	"os/signal"
	"syscall"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()
	_ = ctx
	c := make(chan int, 1)
	l := log.New(chw{c}, "", 0)
	<-ctx.Done()
	l.Print("bye")
}

type chw struct{ c chan int }

func (w chw) Write(p []byte) (int, error) {
	select {
	case w.c <- 1:
	default:
	}
	return len(p), nil
}
