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

type w struct{ runner }

func use(r runner) { r.Run() }
func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGTERM)
	defer stop()
	use(a{})
	x := w{hang{make(chan int)}}
	<-ctx.Done()
	use(x)
}
