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

type wrap struct{ r runner }

func (w wrap) Run() { w.r.Run() }
func chain(r runner, n int) runner {
	if n == 0 {
		return r
	}
	return chain(wrap{r}, n-1)
}
func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGTERM)
	defer stop()
	r := chain(hang{make(chan int)}, 2)
	chain(a{}, 1).Run()
	<-ctx.Done()
	r.Run()
}
