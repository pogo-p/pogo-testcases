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

type mgr struct{}

func (*mgr) do(r runner) { r.Run() }
func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGTERM)
	defer stop()
	m := &mgr{}
	m.do(a{})
	f := (*mgr).do
	<-ctx.Done()
	f(m, hang{make(chan int)})
}
