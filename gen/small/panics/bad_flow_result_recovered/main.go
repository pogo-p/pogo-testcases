// want: hangs

package main

import (
	"context"
	"os"
	"os/signal"
	"syscall"
)

type runner interface{ Run() }
type hang struct{ c chan int }

func (h hang) Run() { <-h.c }

type a struct{}

func (a) Run() {}
func pick(n int) (r runner) {
	defer func() {
		if recover() != nil {
			r = hang{make(chan int)}
		}
	}()
	if n > 0 {
		panic("x")
	}
	return a{}
}
func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGTERM)
	defer stop()
	r := pick(len(os.Args))
	<-ctx.Done()
	r.Run()
}
