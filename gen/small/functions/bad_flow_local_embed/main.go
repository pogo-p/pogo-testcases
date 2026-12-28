// want: hangs

package main

import (
	"context"
	"os"
	"os/signal"
	"syscall"
)

type runner interface{ Run() }
type base struct{ c chan int }

func (b *base) Run() { <-b.c }

type a struct{}

func (a) Run() {}

type b2 struct{}

func (b2) Run()    {}
func use(r runner) { r.Run() }
func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGTERM)
	defer stop()
	type local struct{ *base }
	use(a{})
	use(b2{})
	r := pick(local{&base{make(chan int)}})
	<-ctx.Done()
	use(r)
}
func pick(r runner) runner {
	if len(os.Args) > 5 {
		return a{}
	}
	return r
}
