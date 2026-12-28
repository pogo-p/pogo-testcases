// want: exits

package main

import (
	"context"
	"os"
	"os/signal"
	"syscall"
)

type sender interface{ send(int) }
type plain struct{}

func (plain) send(int) {}

type queue struct{ posts chan int }

func (q *queue) send(s int) {
	//pogo:returns the queue is read until the end
	q.posts <- s
}
func main() {
	ctx, stop := signal.NotifyContext(context.Background(), os.Interrupt, syscall.SIGTERM)
	defer stop()
	a := struct{ s sender }{plain{}}
	if len(os.Args) > 1 {
		a.s = &queue{make(chan int, 9)}
	}
	a.s.send(1)
	<-ctx.Done()
}
