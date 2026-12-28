// want: hangs

package main

import (
	"context"
	"os/signal"
	"syscall"
)

type sizer interface{ Size() int }
type small struct{}

func (small) Size() int { return 1 }

type live struct{ c chan int }

func (l live) Size() int { return <-l.c }
func total(ss ...sizer) int {
	n := 0
	for _, s := range ss {
		n += s.Size()
	}
	return n
}
func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGTERM)
	defer stop()
	total(small{})
	<-ctx.Done()
	total(small{}, live{make(chan int)})
}
