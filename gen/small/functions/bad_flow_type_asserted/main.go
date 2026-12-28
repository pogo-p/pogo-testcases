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
func use(v any) {
	if r, ok := v.(runner); ok {
		r.Run()
	}
}
func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGTERM)
	defer stop()
	use(a{})
	<-ctx.Done()
	use(hang{make(chan int)})
}
