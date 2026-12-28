// want: hangs

package main

import (
	"context"
	"os/signal"
	"syscall"
)

type runner interface{ Run() }
type hang struct{ c chan int }

func (h *hang) Run() { <-h.c }

type mid struct{ *hang }
type a struct{}

func (a) Run() {}

type b struct{}

func (b) Run()     {}
func use(r runner) { r.Run() }
func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGTERM)
	defer stop()
	use(a{})
	use(b{})
	<-ctx.Done()
	use(struct{ mid }{mid{&hang{make(chan int)}}})
}
