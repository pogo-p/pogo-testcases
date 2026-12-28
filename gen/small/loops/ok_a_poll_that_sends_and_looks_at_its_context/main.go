// want: exits

package main

import (
	"context"
	"os/signal"
	"syscall"
	"time"
)

var done bool

func spin() int {
	n := 0
	for !done {
		n++
	}
	return n
}

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGTERM)
	defer stop()
	c := make(chan int)
	for {
		select {
		case c <- 1:
		default:
		}
		if ctx.Err() != nil {
			return
		}
		time.Sleep(time.Second)
	}
}
