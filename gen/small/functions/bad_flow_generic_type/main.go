// want: hangs

package main

import (
	"context"
	"os/signal"
	"syscall"
)

type runner interface{ Run() }
type box[T any] struct{ c chan T }

func (b *box[T]) Run() { <-b.c }

type a struct{}

func (a) Run() {}

type b2 struct{}

func (b2) Run() {}
func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGTERM)
	defer stop()
	var r runner = &box[int]{make(chan int)}
	use(a{})
	use(b2{})
	<-ctx.Done()
	use(r)
}
func use(r runner) { r.Run() }
