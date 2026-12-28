// want: exits

package main

import (
	"context"
	"errors"
	"os/signal"
	"syscall"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGTERM)
	defer stop()
	c := make(chan int, 3)
	i := 0
	var err error
	for err == nil {
		c <- 1
		i++
		if i == 3 {
			err = errors.New("x")
		}
	}
	<-ctx.Done()
}
