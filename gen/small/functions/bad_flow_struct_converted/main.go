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

type s1 struct{ r runner }
type s2 struct{ r runner }

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGTERM)
	defer stop()
	x := &s2{a{}}
	*x = s2(s1{hang{make(chan int)}})
	<-ctx.Done()
	x.r.Run()
}
