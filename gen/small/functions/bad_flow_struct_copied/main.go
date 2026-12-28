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

type in struct{ r runner }
type out struct{ in in }

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGTERM)
	defer stop()
	o := out{in{a{}}}
	n := in{hang{make(chan int)}}
	o.in = n
	<-ctx.Done()
	o.in.r.Run()
}
