// want: hangs

package main

import (
	"context"
	"os/signal"
	"sync/atomic"
	"syscall"
)

type runner interface{ Run() }
type hang struct{ c chan int }

func (h hang) Run() { <-h.c }

type a struct{}

func (a) Run() {}

type svc struct{ r runner }

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGTERM)
	defer stop()
	var p atomic.Pointer[svc]
	p.Store(&svc{a{}})
	p.Store(&svc{hang{make(chan int)}})
	<-ctx.Done()
	p.Load().r.Run()
}
