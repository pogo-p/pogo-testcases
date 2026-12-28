// want: hangs

package main

import (
	"context"
	"os/signal"
	"syscall"
)

type runner interface{ Run() }
type doer interface{ do(runner) }
type hang struct{ c chan int }

func (h hang) Run() { <-h.c }

type a struct{}

func (a) Run() {}

type mgr struct{}

func (*mgr) do(r runner) { r.Run() }

type top struct{ *mgr }

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGTERM)
	defer stop()
	m := &mgr{}
	m.do(a{})
	var d doer = top{m}
	<-ctx.Done()
	d.do(hang{make(chan int)})
}
