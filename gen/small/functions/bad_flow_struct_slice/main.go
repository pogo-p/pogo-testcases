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

type item struct {
	name string
	r    runner
}

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGTERM)
	defer stop()
	xs := []item{{"a", a{}}, {"h", hang{make(chan int)}}}
	<-ctx.Done()
	for _, x := range xs {
		x.r.Run()
	}
}
