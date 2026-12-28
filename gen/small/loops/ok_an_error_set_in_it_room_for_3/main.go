// want: exits

package main

import (
	"context"
	"errors"
	"os/signal"
	"syscall"
)

var limit = 3

type list []int

func (l list) all(yield func(int) bool) {
	for _, x := range l {
		if !yield(x) {
			return
		}
	}
}

func three(yield func(int) bool) {
	for i := range 3 {
		if !yield(i) {
			return
		}
	}
}

func each(xs []int, c chan int) {
	for range xs {
		c <- 1
	}
}

func upTo(n int, c chan int) {
	for i := 0; i < n; i++ {
		c <- 1
	}
}

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGTERM)
	defer stop()
	c := make(chan int, 3)
	var err error
	for i := 0; err == nil; i++ {
		if i == 2 {
			err = errors.New("x")
		}
		c <- 1
	}
	<-ctx.Done()
}
