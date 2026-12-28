// want: hangs

package main

import (
	"context"
	"os/signal"
	"syscall"
)

type runner interface{ Run() }
type base struct{ c chan int }

func (b *base) Run() { <-b.c }
func use(r runner)   { r.Run() }
func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGTERM)
	defer stop()
	type local struct{ *base }
	<-ctx.Done()
	use(local{&base{make(chan int)}})
}
