// want: hangs

package main

import (
	"context"
	"os/signal"
	"syscall"
)

type runner interface{ Run() }
type hang struct{ c chan int }

func (h hang) Run() { <-h.c }

type a struct{}

func (a) Run() {}
func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGTERM)
	defer stop()
	q := make(chan runner, 2)
	q <- a{}
	q <- hang{make(chan int)}
	<-ctx.Done()
	(<-q).Run()
	(<-q).Run()
}
